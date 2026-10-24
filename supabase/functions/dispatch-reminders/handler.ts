// Called every minute by pg_cron (see migration 20261024001200). Only requests
// carrying the shared CRON_SECRET are accepted.

import { type DispatchDeps, dispatchDue } from '../_shared/dispatch.ts';
import { ApiError } from '../_shared/errors.ts';
import { constantTimeEqual, json } from '../_shared/http.ts';

export function createDispatchHandler(deps: DispatchDeps & { cronSecret: string }) {
  return async (req: Request): Promise<Response> => {
    if (req.method !== 'POST') throw new ApiError(405, 'method_not_allowed');
    if (!constantTimeEqual(req.headers.get('x-cron-secret') ?? '', deps.cronSecret)) {
      throw new ApiError(401, 'unauthorized');
    }
    const summary = await dispatchDue(deps);
    if (summary.claimed) deps.log.info('dispatch finished', { ...summary });
    return json(summary);
  };
}
