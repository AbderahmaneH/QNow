import { corsFromEnv, loggerFor } from '../_shared/bootstrap.ts';
import { createServiceRpc } from '../_shared/db.ts';
import { serveJson } from '../_shared/http.ts';
import { createManageBookingHandler } from './handler.ts';

const handler = createManageBookingHandler({ rpc: createServiceRpc() });

Deno.serve(serveJson(handler, { cors: corsFromEnv(), log: loggerFor('manage-booking') }));
