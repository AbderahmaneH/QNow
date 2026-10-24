import { corsFromEnv, loggerFor } from '../_shared/bootstrap.ts';
import { createServiceRpc } from '../_shared/db.ts';
import { publicBookingUrl } from '../_shared/env.ts';
import { serveJson } from '../_shared/http.ts';
import { createPublicBookingHandler } from './handler.ts';

const handler = createPublicBookingHandler({ rpc: createServiceRpc(), publicBookingUrl: publicBookingUrl() });

Deno.serve(serveJson(handler, { cors: corsFromEnv(), log: loggerFor('public-booking') }));
