import type { MessageProvider, SendResult } from './types.ts';

// Email through Resend (https://resend.com). EMAIL_FROM must be an address on
// a domain you verified with Resend, e.g. "Bookings <no-reply@yourdomain.com>".
export function createResendProvider(
  config: { apiKey: string; from: string },
  fetchImpl: typeof fetch = fetch,
): MessageProvider {
  return {
    name: 'resend',
    async send(message): Promise<SendResult> {
      let res: Response;
      try {
        res = await fetchImpl('https://api.resend.com/emails', {
          method: 'POST',
          headers: { Authorization: `Bearer ${config.apiKey}`, 'Content-Type': 'application/json' },
          body: JSON.stringify({
            from: config.from,
            to: [message.to],
            subject: message.subject ?? '',
            text: message.text,
            html: message.html,
          }),
        });
      } catch (error) {
        return { ok: false, error: `resend network error: ${error}`, retryable: true };
      }
      const body = await res.json().catch(() => ({})) as { id?: string; message?: string; name?: string };
      if (res.ok && body.id) return { ok: true, providerMessageId: body.id };
      return {
        ok: false,
        error: `resend ${res.status}: ${body.message ?? body.name ?? 'request failed'}`,
        retryable: res.status === 429 || res.status >= 500,
        invalidRecipient: res.status === 422,
      };
    },
  };
}
