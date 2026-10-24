import { loggerFor } from '../_shared/bootstrap.ts';
import { createServiceRpc } from '../_shared/db.ts';
import { publicBookingUrl, required } from '../_shared/env.ts';
import { serveJson } from '../_shared/http.ts';
import { providersFromEnv } from '../_shared/messaging/registry.ts';
import { createDispatchHandler } from './handler.ts';

const log = loggerFor('dispatch-reminders');
const handler = createDispatchHandler({
  rpc: createServiceRpc(),
  providers: providersFromEnv((name) => Deno.env.get(name), log),
  publicBookingUrl: publicBookingUrl(),
  cronSecret: required('CRON_SECRET'),
  log,
});

// Server-to-server only: no browser origins allowed.
Deno.serve(serveJson(handler, { cors: { allowedOrigins: [] }, log }));
