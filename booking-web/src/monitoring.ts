// Optional browser error reporting to Sentry (VITE_SENTRY_DSN), without the
// SDK, to keep the page light. Only error type, message and page path are
// sent: never form contents or the manage token.

export function installErrorReporting(dsn: string | undefined, environment: string): void {
  if (!dsn) return;
  let target: { endpoint: string; key: string };
  try {
    const url = new URL(dsn);
    target = {
      endpoint: `${url.protocol}//${url.host}/api/${url.pathname.replace(/^\/+/, '')}/envelope/`,
      key: url.username,
    };
  } catch {
    return;
  }

  let sent = 0;
  const report = (type: string, message: string) => {
    if (sent++ >= 5) return; // a broken page should not flood Sentry
    const eventId = crypto.randomUUID().replaceAll('-', '');
    const event = {
      event_id: eventId,
      timestamp: Date.now() / 1000,
      platform: 'javascript',
      level: 'error',
      environment,
      request: { url: location.origin + location.pathname.replace(/^\/m\/.+$/, '/m/[token]') },
      exception: { values: [{ type, value: message.slice(0, 500) }] },
    };
    const body = [
      JSON.stringify({ event_id: eventId, sent_at: new Date().toISOString() }),
      JSON.stringify({ type: 'event' }),
      JSON.stringify(event),
    ].join('\n');
    fetch(`${target.endpoint}?sentry_key=${target.key}&sentry_version=7`, {
      method: 'POST',
      body,
      keepalive: true,
    }).catch(() => {});
  };

  addEventListener('error', (e) => report(e.error?.name ?? 'Error', e.message));
  addEventListener('unhandledrejection', (e) => {
    const reason = e.reason;
    report(reason?.name ?? 'UnhandledRejection', String(reason?.message ?? reason));
  });
}
