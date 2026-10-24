import type { MessageProvider, SendResult } from './types.ts';

// Twilio Programmable Messaging, for SMS and WhatsApp.
//
// WhatsApp messages a business sends first (confirmations, reminders) must
// use templates approved by Meta. Map each message to a Twilio Content SID in
// TWILIO_WHATSAPP_TEMPLATES, e.g. {"reminder:fr": "HX...", "reminder": "HX..."}.
// Without a mapping the text is sent as-is, which only works in the Twilio
// sandbox or inside a 24-hour customer-initiated conversation.

export interface TwilioConfig {
  accountSid: string;
  authToken: string;
  smsFrom?: string;
  messagingServiceSid?: string;
  whatsappFrom?: string;
  statusCallbackUrl?: string;
  whatsappTemplates?: Record<string, string>;
}

// Twilio error codes that mean the recipient will never work.
const INVALID_RECIPIENT = new Set([21211, 21212, 21214, 21408, 21610, 21612, 21614, 63003, 63024]);

export function createTwilioProvider(
  config: TwilioConfig,
  channel: 'sms' | 'whatsapp',
  fetchImpl: typeof fetch = fetch,
): MessageProvider {
  const endpoint = `https://api.twilio.com/2010-04-01/Accounts/${config.accountSid}/Messages.json`;
  const auth = `Basic ${btoa(`${config.accountSid}:${config.authToken}`)}`;

  return {
    name: 'twilio',
    async send(message): Promise<SendResult> {
      const params = new URLSearchParams();
      if (channel === 'whatsapp') {
        if (!config.whatsappFrom) return { ok: false, error: 'TWILIO_WHATSAPP_FROM is not set', retryable: false };
        params.set('To', `whatsapp:${message.to}`);
        params.set('From', `whatsapp:${config.whatsappFrom}`);
        const tpl = message.template;
        const contentSid = tpl &&
          (config.whatsappTemplates?.[`${tpl.name}:${tpl.language}`] ?? config.whatsappTemplates?.[tpl.name]);
        if (contentSid && tpl) {
          params.set('ContentSid', contentSid);
          params.set(
            'ContentVariables',
            JSON.stringify(Object.fromEntries(tpl.variables.map((value, i) => [String(i + 1), value]))),
          );
        } else {
          params.set('Body', message.text);
        }
      } else {
        params.set('To', message.to);
        if (config.messagingServiceSid) params.set('MessagingServiceSid', config.messagingServiceSid);
        else if (config.smsFrom) params.set('From', config.smsFrom);
        else {return {
            ok: false,
            error: 'TWILIO_SMS_FROM or TWILIO_MESSAGING_SERVICE_SID is not set',
            retryable: false,
          };}
        params.set('Body', message.text);
      }
      if (config.statusCallbackUrl) params.set('StatusCallback', config.statusCallbackUrl);

      let res: Response;
      try {
        res = await fetchImpl(endpoint, {
          method: 'POST',
          headers: { Authorization: auth, 'Content-Type': 'application/x-www-form-urlencoded' },
          body: params,
        });
      } catch (error) {
        return { ok: false, error: `twilio network error: ${error}`, retryable: true };
      }
      const body = await res.json().catch(() => ({})) as { sid?: string; code?: number; message?: string };
      if (res.ok && body.sid) return { ok: true, providerMessageId: body.sid };

      const invalidRecipient = body.code !== undefined && INVALID_RECIPIENT.has(body.code);
      return {
        ok: false,
        error: `twilio ${res.status}${body.code ? ` ${body.code}` : ''}: ${body.message ?? 'request failed'}`,
        retryable: !invalidRecipient && (res.status === 429 || res.status >= 500),
        invalidRecipient,
      };
    },
  };
}

// Twilio signs webhooks: base64(HMAC-SHA1(authToken, url + sorted key/value pairs)).
export async function twilioSignature(authToken: string, url: string, params: URLSearchParams): Promise<string> {
  const keys = [...new Set(params.keys())].sort();
  let data = url;
  for (const key of keys) {
    for (const value of params.getAll(key)) data += key + value;
  }
  const key = await crypto.subtle.importKey(
    'raw',
    new TextEncoder().encode(authToken),
    { name: 'HMAC', hash: 'SHA-1' },
    false,
    ['sign'],
  );
  const mac = await crypto.subtle.sign('HMAC', key, new TextEncoder().encode(data));
  return btoa(String.fromCharCode(...new Uint8Array(mac)));
}

// Twilio statuses -> ours. Others (queued, sending, sent, accepted) are not final.
export function mapTwilioStatus(status: string | null): 'delivered' | 'failed' | null {
  if (status === 'delivered' || status === 'read') return 'delivered';
  if (status === 'failed' || status === 'undelivered') return 'failed';
  return null;
}
