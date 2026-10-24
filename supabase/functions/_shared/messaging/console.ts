import type { Logger } from '../log.ts';
import type { Channel, MessageProvider } from './types.ts';

// Development only: logs the message instead of sending it.
export function createConsoleProvider(channel: Channel, log: Logger): MessageProvider {
  return {
    name: 'console',
    send(message) {
      const masked = message.to.length > 4 ? `…${message.to.slice(-4)}` : '…';
      log.info('console provider: message not sent (development)', {
        channel,
        to: masked,
        subject: message.subject,
        title: message.title,
        text: message.text,
      });
      return Promise.resolve({ ok: true, providerMessageId: `console-${crypto.randomUUID()}` });
    },
  };
}

// Production default for a channel nobody configured: fail clearly instead of
// pretending the message went out.
export function createDisabledProvider(channel: Channel): MessageProvider {
  return {
    name: 'disabled',
    send() {
      return Promise.resolve({ ok: false, error: `${channel}_not_configured`, retryable: false });
    },
  };
}
