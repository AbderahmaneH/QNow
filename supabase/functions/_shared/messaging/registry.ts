import { type EnvSource, isProduction, optional, required, supabaseUrl } from '../env.ts';
import type { Logger } from '../log.ts';
import { createConsoleProvider, createDisabledProvider } from './console.ts';
import { createFcmProvider, type ServiceAccount } from './fcm.ts';
import { createResendProvider } from './resend.ts';
import { createTwilioProvider, type TwilioConfig } from './twilio.ts';
import type { Channel, MessageProvider, Providers } from './types.ts';

// Picks a provider per channel from SMS_PROVIDER, WHATSAPP_PROVIDER,
// EMAIL_PROVIDER and PUSH_PROVIDER. Unset channels log to the console in
// development and fail clearly in production (APP_ENV=production).
export function providersFromEnv(env: EnvSource, log: Logger): Providers {
  const fallback = isProduction(env) ? 'disabled' : 'console';
  let twilio: TwilioConfig | undefined;
  const twilioConfig = () =>
    twilio ??= {
      accountSid: required('TWILIO_ACCOUNT_SID', env),
      authToken: required('TWILIO_AUTH_TOKEN', env),
      smsFrom: optional('TWILIO_SMS_FROM', env),
      messagingServiceSid: optional('TWILIO_MESSAGING_SERVICE_SID', env),
      whatsappFrom: optional('TWILIO_WHATSAPP_FROM', env),
      statusCallbackUrl: `${supabaseUrl(env)}/functions/v1/message-status/twilio`,
      whatsappTemplates: JSON.parse(optional('TWILIO_WHATSAPP_TEMPLATES', env) ?? '{}'),
    };

  const pick = (channel: Channel, name: string): MessageProvider => {
    switch (`${channel}:${name}`) {
      case `${channel}:console`:
        return createConsoleProvider(channel, log);
      case `${channel}:disabled`:
        return createDisabledProvider(channel);
      case 'sms:twilio':
        return createTwilioProvider(twilioConfig(), 'sms');
      case 'whatsapp:twilio':
        return createTwilioProvider(twilioConfig(), 'whatsapp');
      case 'email:resend':
        return createResendProvider({ apiKey: required('RESEND_API_KEY', env), from: required('EMAIL_FROM', env) });
      case 'push:fcm':
        return createFcmProvider(JSON.parse(required('FCM_SERVICE_ACCOUNT_JSON', env)) as ServiceAccount);
      default:
        throw new Error(`Unknown provider "${name}" for channel ${channel}`);
    }
  };

  return {
    sms: pick('sms', optional('SMS_PROVIDER', env) ?? fallback),
    whatsapp: pick('whatsapp', optional('WHATSAPP_PROVIDER', env) ?? fallback),
    email: pick('email', optional('EMAIL_PROVIDER', env) ?? fallback),
    push: pick('push', optional('PUSH_PROVIDER', env) ?? fallback),
  };
}
