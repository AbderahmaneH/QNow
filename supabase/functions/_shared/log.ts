// Structured logs (one JSON object per line, visible in Supabase > Edge
// Functions > Logs) plus optional error reporting to Sentry when SENTRY_DSN is
// set. Never pass phone numbers, emails, names or tokens as log fields.

export interface Logger {
  info(message: string, fields?: Record<string, unknown>): void;
  warn(message: string, fields?: Record<string, unknown>): void;
  error(message: string, fields?: Record<string, unknown>): void;
  report(error: unknown, fields?: Record<string, unknown>): Promise<void>;
}

interface SentryTarget {
  endpoint: string;
  publicKey: string;
  dsn: string;
}

function parseDsn(dsn: string | undefined): SentryTarget | null {
  if (!dsn) return null;
  try {
    const url = new URL(dsn);
    const projectId = url.pathname.replace(/^\/+/, '');
    if (!url.username || !projectId) return null;
    return {
      endpoint: `${url.protocol}//${url.host}/api/${projectId}/envelope/`,
      publicKey: url.username,
      dsn,
    };
  } catch {
    return null;
  }
}

export function createLogger(
  functionName: string,
  options: { sentryDsn?: string; environment?: string; fetchImpl?: typeof fetch } = {},
): Logger {
  const sentry = parseDsn(options.sentryDsn);
  const doFetch = options.fetchImpl ?? fetch;

  const write = (level: string, message: string, fields?: Record<string, unknown>) => {
    const line = JSON.stringify({ level, fn: functionName, msg: message, ...fields, ts: new Date().toISOString() });
    if (level === 'error') console.error(line);
    else if (level === 'warn') console.warn(line);
    else console.log(line);
  };

  return {
    info: (message, fields) => write('info', message, fields),
    warn: (message, fields) => write('warn', message, fields),
    error: (message, fields) => write('error', message, fields),
    async report(error, fields) {
      if (!sentry) return;
      const err = error instanceof Error ? error : new Error(String(error));
      const eventId = crypto.randomUUID().replaceAll('-', '');
      const event = {
        event_id: eventId,
        timestamp: Date.now() / 1000,
        platform: 'javascript',
        level: 'error',
        environment: options.environment ?? 'development',
        tags: { function: functionName },
        extra: fields ?? {},
        exception: { values: [{ type: err.name, value: err.message }] },
      };
      const body = [
        JSON.stringify({ event_id: eventId, dsn: sentry.dsn, sent_at: new Date().toISOString() }),
        JSON.stringify({ type: 'event' }),
        JSON.stringify(event),
      ].join('\n');
      try {
        await doFetch(sentry.endpoint, {
          method: 'POST',
          headers: {
            'Content-Type': 'application/x-sentry-envelope',
            'X-Sentry-Auth': `Sentry sentry_version=7, sentry_key=${sentry.publicKey}, sentry_client=booking-edge/1.0`,
          },
          body,
        });
      } catch (sendError) {
        write('warn', 'sentry report failed', { error: String(sendError) });
      }
    },
  };
}
