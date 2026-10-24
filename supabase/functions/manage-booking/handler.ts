// Customer self-service from the link in their messages. The secret token is
// sent in the x-manage-token header (not the URL) so it stays out of logs.
//
//   GET  /manage-booking                  appointment details and allowed actions
//   GET  /manage-booking/slots?from&to    free times to move to
//   POST /manage-booking/confirm          "I will come"
//   POST /manage-booking/cancel           { reason? }
//   POST /manage-booking/reschedule       { start_at, staff_id? }

import { sha256Hex } from '../_shared/bootstrap.ts';
import type { Rpc } from '../_shared/db.ts';
import { ApiError } from '../_shared/errors.ts';
import { clientIp, json, readJson, routeSegments } from '../_shared/http.ts';
import { enforceRateLimits } from '../_shared/rate_limit.ts';
import { cancelRequest, manageSlotsQuery, manageToken, parse, rescheduleRequest } from '../_shared/validation.ts';

export interface ManageBookingDeps {
  rpc: Rpc;
}

export function createManageBookingHandler(deps: ManageBookingDeps) {
  return async (req: Request): Promise<Response> => {
    const [action = ''] = routeSegments(req, 'manage-booking');
    const token = parse(manageToken, req.headers.get('x-manage-token') ?? '');
    const ip = clientIp(req);
    const tokenKey = (await sha256Hex(token)).slice(0, 32);

    if (req.method === 'GET') {
      await enforceRateLimits(deps.rpc, [
        ip ? { key: `manage-read:${ip}`, max: 60, windowSeconds: 60 } : null,
        { key: `manage-read:${tokenKey}`, max: 120, windowSeconds: 600 },
      ]);
      if (action === '') {
        return json(await deps.rpc('manage_get_appointment', { p_token: token }));
      }
      if (action === 'slots') {
        const query = parse(manageSlotsQuery, Object.fromEntries(new URL(req.url).searchParams));
        const slots = await deps.rpc<unknown[]>('manage_get_slots', {
          p_token: token,
          p_from: query.from,
          p_to: query.to,
        });
        return json({ slots: slots ?? [] });
      }
    }

    if (req.method === 'POST') {
      await enforceRateLimits(deps.rpc, [
        ip ? { key: `manage-write:${ip}`, max: 30, windowSeconds: 600 } : null,
        { key: `manage-write:${tokenKey}`, max: 10, windowSeconds: 600 },
      ]);
      if (action === 'confirm') {
        return json(await deps.rpc('manage_confirm', { p_token: token }));
      }
      if (action === 'cancel') {
        const body = parse(cancelRequest, await readJson(req));
        return json(await deps.rpc('manage_cancel', { p_token: token, p_reason: body.reason ?? null }));
      }
      if (action === 'reschedule') {
        const body = parse(rescheduleRequest, await readJson(req));
        return json(
          await deps.rpc('manage_reschedule', {
            p_token: token,
            p_start_at: body.start_at,
            p_staff_id: body.staff_id ?? null,
          }),
        );
      }
    }

    throw new ApiError(404, 'not_found');
  };
}
