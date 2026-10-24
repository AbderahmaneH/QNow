import type { Rpc } from './db.ts';
import type { Logger } from './log.ts';
import {
  type CustomerKind,
  formatWhen,
  isStaffKind,
  type Lang,
  type MessageKind,
  type MessageVars,
  renderCustomerMessage,
  renderStaffPush,
  toLang,
  WHATSAPP_VARIABLES,
} from './messaging/templates.ts';
import type { Channel, OutboundMessage, Providers, SendResult } from './messaging/types.ts';

// Shape of one row returned by claim_due_reminders().
export interface ClaimedMessage {
  id: string;
  kind: MessageKind;
  channel: Channel;
  attempt: number;
  max_attempts: number;
  offset_minutes: number | null;
  business_id: string;
  appointment: { id: string; status: string; start_at: string; end_at: string };
  service_name: string;
  staff_name: string;
  business: { name: string; slug: string; timezone: string; country_code: string | null };
  customer: { full_name: string; phone: string | null; email: string | null } | null;
  recipient_user_id: string | null;
  push_tokens: string[] | null;
  language: string | null;
}

export interface DispatchDeps {
  rpc: Rpc;
  providers: Providers;
  publicBookingUrl: string;
  log: Logger;
  now?: () => number;
}

export interface DispatchSummary {
  claimed: number;
  sent: number;
  retrying: number;
  failed: number;
}

interface Outcome {
  provider: string;
  result: SendResult;
}

export async function dispatchDue(
  deps: DispatchDeps,
  options: { batchSize?: number; timeBudgetMs?: number; concurrency?: number } = {},
): Promise<DispatchSummary> {
  const now = deps.now ?? Date.now;
  const batchSize = options.batchSize ?? 25;
  const budget = options.timeBudgetMs ?? 40_000;
  const concurrency = options.concurrency ?? 5;
  const started = now();
  const summary: DispatchSummary = { claimed: 0, sent: 0, retrying: 0, failed: 0 };

  while (now() - started < budget) {
    const rows = await deps.rpc<{ msg: ClaimedMessage }[]>('claim_due_reminders', { p_limit: batchSize });
    if (!rows?.length) break;
    summary.claimed += rows.length;
    await pool(rows.map((row) => row.msg), concurrency, (message) => processMessage(deps, message, summary, now));
    if (rows.length < batchSize) break;
  }
  return summary;
}

async function processMessage(
  deps: DispatchDeps,
  message: ClaimedMessage,
  summary: DispatchSummary,
  now: () => number,
): Promise<void> {
  const started = now();
  let outcome: Outcome;
  try {
    outcome = message.channel === 'push' ? await sendPush(deps, message) : await sendToCustomer(deps, message);
  } catch (error) {
    outcome = {
      provider: deps.providers[message.channel]?.name ?? 'unknown',
      result: { ok: false, error: String(error), retryable: true },
    };
    deps.log.error('send threw', { reminder_id: message.id, error: String(error) });
  }

  const status = await deps.rpc<string>('complete_reminder', {
    p_reminder_id: message.id,
    p_success: outcome.result.ok,
    p_provider: outcome.provider,
    p_provider_message_id: outcome.result.ok ? outcome.result.providerMessageId ?? null : null,
    p_error: outcome.result.ok ? null : outcome.result.error,
    p_retryable: outcome.result.ok ? true : outcome.result.retryable,
    p_duration_ms: Math.round(now() - started),
  });

  if (status === 'sent') summary.sent++;
  else if (status === 'queued') summary.retrying++;
  else summary.failed++;

  if (!outcome.result.ok) {
    deps.log.warn('message not sent', {
      reminder_id: message.id,
      kind: message.kind,
      channel: message.channel,
      attempt: message.attempt,
      status,
      error: outcome.result.error,
    });
  }
}

function variables(message: ClaimedMessage, lang: Lang, link: string, bookingLink: string): MessageVars {
  const { date, time } = formatWhen(
    message.appointment.start_at,
    message.business.timezone,
    lang,
    message.business.country_code,
  );
  return {
    customer: message.customer?.full_name.trim().split(/\s+/)[0] ?? '',
    business: message.business.name,
    service: message.service_name,
    staff: message.staff_name,
    date,
    time,
    link,
    bookingLink,
  };
}

async function sendToCustomer(deps: DispatchDeps, message: ClaimedMessage): Promise<Outcome> {
  const provider = deps.providers[message.channel];
  const customer = message.customer;
  const to = message.channel === 'email' ? customer?.email : customer?.phone;
  if (!customer || !to) {
    return { provider: provider.name, result: { ok: false, error: 'missing_contact', retryable: false } };
  }
  if (isStaffKind(message.kind)) {
    return { provider: provider.name, result: { ok: false, error: 'unexpected_kind', retryable: false } };
  }

  // Paid channels count against the plan once per message, not per retry.
  if (message.attempt === 1) {
    const allowed = await deps.rpc<boolean>('consume_message_quota', { p_business_id: message.business_id });
    if (!allowed) return { provider: provider.name, result: { ok: false, error: 'quota_exceeded', retryable: false } };
  }

  const lang = toLang(message.language);
  const bookingLink = `${deps.publicBookingUrl}/${message.business.slug}`;
  const link = message.kind === 'cancelled'
    ? ''
    : `${deps.publicBookingUrl}/m/${await deps.rpc<string>('issue_manage_token', {
      p_appointment_id: message.appointment.id,
    })}`;
  const vars = variables(message, lang, link, bookingLink);
  const rendered = renderCustomerMessage(message.kind as CustomerKind, lang, vars);
  const outbound: OutboundMessage = {
    channel: message.channel,
    to,
    text: rendered.text,
    subject: rendered.subject,
    html: rendered.html,
    template: {
      name: message.kind,
      language: lang,
      variables: WHATSAPP_VARIABLES.map((
        key,
      ) => (key === 'link' && message.kind === 'cancelled' ? bookingLink : vars[key])),
    },
  };
  return { provider: provider.name, result: await provider.send(outbound) };
}

async function sendPush(deps: DispatchDeps, message: ClaimedMessage): Promise<Outcome> {
  const provider = deps.providers.push;
  const tokens = message.push_tokens ?? [];
  if (!tokens.length || !isStaffKind(message.kind)) {
    return { provider: provider.name, result: { ok: false, error: 'no_devices', retryable: false } };
  }
  const lang = toLang(message.language);
  const vars = variables(message, lang, '', '');
  vars.customer = message.customer?.full_name ?? '';
  const { title, body } = renderStaffPush(message.kind, lang, vars);

  let delivered: string | undefined;
  let lastError = 'push failed';
  let retryable = false;
  for (const token of tokens) {
    const result = await provider.send({
      channel: 'push',
      to: token,
      title,
      text: body,
      data: { kind: message.kind, appointment_id: message.appointment.id },
    });
    if (result.ok) {
      delivered ??= result.providerMessageId ?? 'ok';
      continue;
    }
    lastError = result.error;
    retryable ||= result.retryable;
    if (result.invalidRecipient) await deps.rpc('remove_device_token', { p_token: token });
  }
  return {
    provider: provider.name,
    result: delivered ? { ok: true, providerMessageId: delivered } : { ok: false, error: lastError, retryable },
  };
}

async function pool<T>(items: T[], size: number, worker: (item: T) => Promise<void>): Promise<void> {
  let next = 0;
  const runners = Array.from({ length: Math.min(size, items.length) }, async () => {
    while (next < items.length) {
      const item = items[next++];
      await worker(item);
    }
  });
  await Promise.all(runners);
}
