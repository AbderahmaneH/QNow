import { type ClaimedMessage, dispatchDue } from '../_shared/dispatch.ts';
import type { Providers } from '../_shared/messaging/types.ts';
import { assert, assertEquals, assertStringIncludes, fakeRpc, recordingProvider, silentLog } from './helpers.ts';

function claimed(overrides: Partial<ClaimedMessage> = {}): ClaimedMessage {
  return {
    id: crypto.randomUUID(),
    kind: 'reminder',
    channel: 'sms',
    attempt: 1,
    max_attempts: 5,
    offset_minutes: 1440,
    business_id: 'biz-1',
    appointment: {
      id: 'appt-1',
      status: 'confirmed',
      start_at: '2027-01-12T09:30:00Z',
      end_at: '2027-01-12T10:00:00Z',
    },
    service_name: 'Coupe',
    staff_name: 'Amine',
    business: { name: 'Salon Karim', slug: 'salon-karim', timezone: 'Africa/Algiers', country_code: 'DZ' },
    customer: { full_name: 'Mehdi Ait Ali', phone: '+213550100001', email: 'mehdi@example.com' },
    recipient_user_id: null,
    push_tokens: null,
    language: 'fr',
    ...overrides,
  };
}

function setup(batch: ClaimedMessage[], options: { quota?: boolean; providers?: Partial<Providers> } = {}) {
  const providers: Providers = {
    sms: recordingProvider('twilio'),
    whatsapp: recordingProvider('twilio'),
    email: recordingProvider('resend'),
    push: recordingProvider('fcm'),
    ...options.providers,
  };
  let served = false;
  const rpc = fakeRpc({
    claim_due_reminders: () => {
      if (served) return [];
      served = true;
      return batch.map((msg) => ({ msg }));
    },
    consume_message_quota: options.quota ?? true,
    issue_manage_token: 'tok_abcdefghijklmnopqrstuvwxyz',
    remove_device_token: null,
    complete_reminder: (args: Record<string, unknown>) =>
      args.p_success ? 'sent' : args.p_retryable ? 'queued' : 'failed',
  });
  const deps = { rpc, providers, publicBookingUrl: 'https://book.example.com', log: silentLog };
  return { rpc, providers, deps };
}

function completion(rpc: ReturnType<typeof fakeRpc>, id: string) {
  return rpc.calls.find((c) => c.fn === 'complete_reminder' && c.args.p_reminder_id === id)?.args;
}

Deno.test('a reminder is rendered in the customer language and sent with a fresh manage link', async () => {
  const message = claimed();
  const { rpc, providers, deps } = setup([message]);
  const summary = await dispatchDue(deps);

  assertEquals(summary, { claimed: 1, sent: 1, retrying: 0, failed: 0 });
  const sms = (providers.sms as ReturnType<typeof recordingProvider>).sent[0];
  assertEquals(sms.to, '+213550100001');
  assertStringIncludes(sms.text, 'Rappel : Coupe chez Salon Karim');
  assertStringIncludes(sms.text, '10:30'); // 09:30 UTC is 10:30 in Algiers
  assertStringIncludes(sms.text, 'https://book.example.com/m/tok_abcdefghijklmnopqrstuvwxyz');
  assertEquals(completion(rpc, message.id)?.p_provider_message_id, 'twilio-1');
});

Deno.test('the plan quota is checked once per message; over quota fails without sending', async () => {
  const first = claimed();
  const retry = claimed({ attempt: 2 });
  const { rpc, providers, deps } = setup([first, retry], { quota: false });
  const summary = await dispatchDue(deps);

  assertEquals(summary.failed, 1);
  assertEquals(summary.sent, 1);
  assertEquals(rpc.calls.filter((c) => c.fn === 'consume_message_quota').length, 1);
  assertEquals(completion(rpc, first.id)?.p_error, 'quota_exceeded');
  assertEquals(completion(rpc, first.id)?.p_retryable, false);
  assertEquals((providers.sms as ReturnType<typeof recordingProvider>).sent.length, 1);
});

Deno.test('a customer without the needed contact detail is a final failure', async () => {
  const message = claimed({ channel: 'email', customer: { full_name: 'X', phone: '+213550100001', email: null } });
  const { rpc, deps } = setup([message]);
  await dispatchDue(deps);
  assertEquals(completion(rpc, message.id)?.p_error, 'missing_contact');
  assertEquals(completion(rpc, message.id)?.p_retryable, false);
});

Deno.test('provider failures are passed back so the database can retry with backoff', async () => {
  const message = claimed();
  const { rpc, deps } = setup([message], {
    providers: { sms: recordingProvider('twilio', () => ({ ok: false, error: 'twilio 503', retryable: true })) },
  });
  const summary = await dispatchDue(deps);
  assertEquals(summary.retrying, 1);
  assertEquals(completion(rpc, message.id)?.p_error, 'twilio 503');
});

Deno.test('a provider that throws is treated as a retryable failure, not a crash', async () => {
  const message = claimed();
  const { rpc, deps } = setup([message], {
    providers: {
      sms: { name: 'broken', send: () => Promise.reject(new Error('boom')) },
    },
  });
  const summary = await dispatchDue(deps);
  assertEquals(summary.retrying, 1);
  assertStringIncludes(String(completion(rpc, message.id)?.p_error), 'boom');
});

Deno.test('cancellation messages link to booking again instead of a manage link', async () => {
  const message = claimed({ kind: 'cancelled', offset_minutes: null, language: 'en' });
  const { rpc, providers, deps } = setup([message]);
  await dispatchDue(deps);
  const sms = (providers.sms as ReturnType<typeof recordingProvider>).sent[0];
  assertStringIncludes(sms.text, 'Book again: https://book.example.com/salon-karim');
  assert(!rpc.calls.some((c) => c.fn === 'issue_manage_token'));
});

Deno.test('staff push goes to every device and dead tokens are removed', async () => {
  const message = claimed({
    kind: 'staff_new_booking',
    channel: 'push',
    offset_minutes: null,
    recipient_user_id: 'owner-1',
    push_tokens: ['live-token', 'dead-token'],
    language: 'en',
  });
  const { rpc, providers, deps } = setup([message], {
    providers: {
      push: recordingProvider(
        'fcm',
        (m) =>
          m.to === 'dead-token'
            ? { ok: false, error: 'UNREGISTERED', retryable: false, invalidRecipient: true }
            : { ok: true, providerMessageId: 'projects/x/messages/1' },
      ),
    },
  });
  const summary = await dispatchDue(deps);

  assertEquals(summary.sent, 1);
  const pushes = (providers.push as ReturnType<typeof recordingProvider>).sent;
  assertEquals(pushes.map((p) => p.to), ['live-token', 'dead-token']);
  assertEquals(pushes[0].title, 'New booking');
  assertStringIncludes(pushes[0].text, 'Mehdi Ait Ali');
  assertEquals(pushes[0].data?.appointment_id, 'appt-1');
  assertEquals(rpc.calls.find((c) => c.fn === 'remove_device_token')?.args.p_token, 'dead-token');
  assert(!rpc.calls.some((c) => c.fn === 'consume_message_quota'), 'push does not count against the plan');
});

Deno.test('the dispatcher keeps claiming until the queue is empty or time runs out', async () => {
  let batches = 0;
  const rpc = fakeRpc({
    claim_due_reminders: () => (batches++ < 3 ? Array.from({ length: 2 }, () => ({ msg: claimed() })) : []),
    consume_message_quota: true,
    issue_manage_token: 'tok_abcdefghijklmnopqrstuvwxyz',
    complete_reminder: 'sent',
  });
  const providers = {
    sms: recordingProvider('twilio'),
    whatsapp: recordingProvider('twilio'),
    email: recordingProvider('resend'),
    push: recordingProvider('fcm'),
  };
  const summary = await dispatchDue(
    { rpc, providers, publicBookingUrl: 'https://book.example.com', log: silentLog },
    { batchSize: 2 },
  );
  assertEquals(summary.claimed, 6);

  let clock = 0;
  const slow = await dispatchDue(
    {
      rpc: fakeRpc({
        claim_due_reminders: () => {
          clock += 50_000;
          return [{ msg: claimed() }, { msg: claimed() }];
        },
        consume_message_quota: true,
        issue_manage_token: 'tok_abcdefghijklmnopqrstuvwxyz',
        complete_reminder: 'sent',
      }),
      providers,
      publicBookingUrl: 'https://book.example.com',
      log: silentLog,
      now: () => clock,
    },
    { batchSize: 2, timeBudgetMs: 40_000 },
  );
  assertEquals(slow.claimed, 2, 'stops after the batch that used up the time budget');
});
