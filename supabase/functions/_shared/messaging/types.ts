// The provider interface. To add a provider (a local SMS gateway, another
// WhatsApp BSP, ...) implement MessageProvider in its own file and add a case
// to registry.ts. Nothing else in the system needs to change.

export type Channel = 'sms' | 'whatsapp' | 'email' | 'push';

export interface OutboundMessage {
  channel: Channel;
  // E.164 phone number, email address or FCM registration token.
  to: string;
  // SMS/WhatsApp body, email plain-text body or push body.
  text: string;
  subject?: string;
  html?: string;
  title?: string;
  data?: Record<string, string>;
  // For WhatsApp approved templates: which message this is and its values.
  template?: { name: string; language: string; variables: string[] };
}

export type SendResult =
  | { ok: true; providerMessageId?: string }
  | { ok: false; error: string; retryable: boolean; invalidRecipient?: boolean };

export interface MessageProvider {
  readonly name: string;
  send(message: OutboundMessage): Promise<SendResult>;
}

export type Providers = Record<Channel, MessageProvider>;
