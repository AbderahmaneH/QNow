import { createFcmProvider } from '../_shared/messaging/fcm.ts';
import { providersFromEnv } from '../_shared/messaging/registry.ts';
import { createResendProvider } from '../_shared/messaging/resend.ts';
import { createTwilioProvider, mapTwilioStatus, twilioSignature } from '../_shared/messaging/twilio.ts';
import { assert, assertEquals, silentLog } from './helpers.ts';

function fakeFetch(respond: (url: string, init: RequestInit) => Response) {
  const calls: { url: string; init: RequestInit }[] = [];
  const impl = ((input: string | URL | Request, init: RequestInit = {}) => {
    const url = String(input);
    calls.push({ url, init });
    return Promise.resolve(respond(url, init));
  }) as typeof fetch;
  return { impl, calls };
}

const twilioConfig = {
  accountSid: 'AC123',
  authToken: 'secret',
  smsFrom: '+15550001111',
  whatsappFrom: '+15550002222',
  statusCallbackUrl: 'https://ref.supabase.co/functions/v1/message-status/twilio',
  whatsappTemplates: { 'reminder:fr': 'HXfr', reminder: 'HXdefault' },
};

Deno.test('twilio SMS posts the right form and returns the message SID', async () => {
  const fetch = fakeFetch(() => Response.json({ sid: 'SM1' }, { status: 201 }));
  const result = await createTwilioProvider(twilioConfig, 'sms', fetch.impl).send({
    channel: 'sms',
    to: '+213551234567',
    text: 'Hello',
  });
  assertEquals(result, { ok: true, providerMessageId: 'SM1' });
  const form = new URLSearchParams(fetch.calls[0].init.body as URLSearchParams);
  assertEquals(form.get('To'), '+213551234567');
  assertEquals(form.get('From'), '+15550001111');
  assertEquals(form.get('Body'), 'Hello');
  assertEquals(form.get('StatusCallback'), twilioConfig.statusCallbackUrl);
});

Deno.test('twilio WhatsApp uses the approved template for the kind and language', async () => {
  const fetch = fakeFetch(() => Response.json({ sid: 'SM2' }, { status: 201 }));
  const provider = createTwilioProvider(twilioConfig, 'whatsapp', fetch.impl);
  await provider.send({
    channel: 'whatsapp',
    to: '+213551234567',
    text: 'free text',
    template: { name: 'reminder', language: 'fr', variables: ['Mehdi', 'Salon'] },
  });
  await provider.send({
    channel: 'whatsapp',
    to: '+213551234567',
    text: 'free text',
    template: { name: 'reminder', language: 'ar', variables: ['Mehdi', 'Salon'] },
  });
  const first = new URLSearchParams(fetch.calls[0].init.body as URLSearchParams);
  assertEquals(first.get('To'), 'whatsapp:+213551234567');
  assertEquals(first.get('ContentSid'), 'HXfr');
  assertEquals(JSON.parse(first.get('ContentVariables')!), { '1': 'Mehdi', '2': 'Salon' });
  assertEquals(first.get('Body'), null);
  assertEquals(new URLSearchParams(fetch.calls[1].init.body as URLSearchParams).get('ContentSid'), 'HXdefault');
});

Deno.test('twilio errors: invalid numbers are final, rate limits and outages retry', async () => {
  const invalid = fakeFetch(() => Response.json({ code: 21211, message: 'Invalid To' }, { status: 400 }));
  const r1 = await createTwilioProvider(twilioConfig, 'sms', invalid.impl).send({
    channel: 'sms',
    to: '+1',
    text: 'x',
  });
  assertEquals(r1.ok, false);
  if (!r1.ok) assertEquals([r1.retryable, r1.invalidRecipient], [false, true]);

  const busy = fakeFetch(() => Response.json({ code: 20429, message: 'Too many' }, { status: 429 }));
  const r2 = await createTwilioProvider(twilioConfig, 'sms', busy.impl).send({ channel: 'sms', to: '+1', text: 'x' });
  if (!r2.ok) assertEquals(r2.retryable, true);

  const down = (() => Promise.reject(new Error('connection reset'))) as typeof fetch;
  const r3 = await createTwilioProvider(twilioConfig, 'sms', down).send({ channel: 'sms', to: '+1', text: 'x' });
  if (!r3.ok) assertEquals(r3.retryable, true);
});

Deno.test('twilio webhook signatures: valid signs, tampering breaks them', async () => {
  const url = 'https://ref.supabase.co/functions/v1/message-status/twilio';
  const params = new URLSearchParams({ MessageSid: 'SM1', MessageStatus: 'delivered', To: '+213551234567' });
  const signature = await twilioSignature('secret', url, params);
  assertEquals(await twilioSignature('secret', url, new URLSearchParams(params)), signature);
  params.set('MessageStatus', 'failed');
  assert((await twilioSignature('secret', url, params)) !== signature);
  assert((await twilioSignature('other', url, new URLSearchParams({ MessageSid: 'SM1' }))) !== signature);
  assertEquals(mapTwilioStatus('read'), 'delivered');
  assertEquals(mapTwilioStatus('undelivered'), 'failed');
  assertEquals(mapTwilioStatus('sent'), null);
});

Deno.test('resend sends one email and reports invalid addresses as final', async () => {
  const ok = fakeFetch(() => Response.json({ id: 'em_1' }));
  const result = await createResendProvider({ apiKey: 'k', from: 'Bookings <a@b.c>' }, ok.impl).send({
    channel: 'email',
    to: 'riad@example.com',
    subject: 'Hi',
    text: 'Body',
    html: '<p>Body</p>',
  });
  assertEquals(result, { ok: true, providerMessageId: 'em_1' });
  assertEquals(JSON.parse(ok.calls[0].init.body as string).to, ['riad@example.com']);

  const bad = fakeFetch(() => Response.json({ message: 'Invalid `to` field' }, { status: 422 }));
  const r = await createResendProvider({ apiKey: 'k', from: 'a@b.c' }, bad.impl).send({
    channel: 'email',
    to: 'x',
    text: 'y',
  });
  if (!r.ok) assertEquals([r.retryable, r.invalidRecipient], [false, true]);
});

Deno.test('fcm signs a service-account JWT once and flags dead tokens', async () => {
  const { privateKey } = await crypto.subtle.generateKey(
    { name: 'RSASSA-PKCS1-v1_5', modulusLength: 2048, publicExponent: new Uint8Array([1, 0, 1]), hash: 'SHA-256' },
    true,
    ['sign', 'verify'],
  );
  const pkcs8 = new Uint8Array(await crypto.subtle.exportKey('pkcs8', privateKey));
  const pem = `-----BEGIN PRIVATE KEY-----\n${btoa(String.fromCharCode(...pkcs8))}\n-----END PRIVATE KEY-----\n`;

  let tokenRequests = 0;
  const fetch = fakeFetch((url, init) => {
    if (url.includes('oauth2')) {
      tokenRequests++;
      const assertion = new URLSearchParams(init.body as URLSearchParams).get('assertion')!;
      assertEquals(assertion.split('.').length, 3);
      return Response.json({ access_token: 'ya29.token', expires_in: 3600 });
    }
    const message = JSON.parse(init.body as string).message;
    if (message.token === 'dead-token') {
      return Response.json(
        { error: { status: 'NOT_FOUND', message: 'not registered', details: [{ errorCode: 'UNREGISTERED' }] } },
        { status: 404 },
      );
    }
    return Response.json({ name: 'projects/demo/messages/1' });
  });
  const provider = createFcmProvider(
    { project_id: 'demo', client_email: 'fcm@demo.iam.gserviceaccount.com', private_key: pem },
    fetch.impl,
  );

  const ok = await provider.send({ channel: 'push', to: 'live-token', title: 'New booking', text: 'Mehdi · Coupe' });
  assertEquals(ok, { ok: true, providerMessageId: 'projects/demo/messages/1' });
  const dead = await provider.send({ channel: 'push', to: 'dead-token', title: 't', text: 'b' });
  if (!dead.ok) assertEquals([dead.retryable, dead.invalidRecipient], [false, true]);
  assertEquals(tokenRequests, 1);
  const sent = JSON.parse(fetch.calls[1].init.body as string).message;
  assertEquals(sent.android.notification.channel_id, 'bookings');
});

Deno.test('providers default to console in development and fail loudly in production', async () => {
  const dev = providersFromEnv(() => undefined, silentLog);
  assertEquals([dev.sms.name, dev.whatsapp.name, dev.email.name, dev.push.name], [
    'console',
    'console',
    'console',
    'console',
  ]);

  const prod = providersFromEnv((name) => (name === 'APP_ENV' ? 'production' : undefined), silentLog);
  const result = await prod.sms.send({ channel: 'sms', to: '+213551234567', text: 'x' });
  assertEquals(result, { ok: false, error: 'sms_not_configured', retryable: false });

  let threw = false;
  try {
    providersFromEnv((name) => (name === 'EMAIL_PROVIDER' ? 'twilio' : undefined), silentLog);
  } catch {
    threw = true;
  }
  assert(threw, 'a provider that cannot handle the channel is a configuration error');
});
