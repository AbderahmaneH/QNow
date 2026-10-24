import { loggerFor } from '../_shared/bootstrap.ts';
import { createServiceRpc } from '../_shared/db.ts';
import { optional, supabaseUrl } from '../_shared/env.ts';
import { serveJson } from '../_shared/http.ts';
import { createMessageStatusHandler } from './handler.ts';

const log = loggerFor('message-status');
const handler = createMessageStatusHandler({
  rpc: createServiceRpc(),
  log,
  twilioAuthToken: optional('TWILIO_AUTH_TOKEN'),
  twilioCallbackUrl: `${supabaseUrl()}/functions/v1/message-status/twilio`,
});

Deno.serve(serveJson(handler, { cors: { allowedOrigins: [] }, log }));
