// Delivery receipts from messaging providers.
//
//   POST /message-status/twilio   Twilio StatusCallback (form-encoded, signed)

import type { Rpc } from '../_shared/db.ts';
import { ApiError } from '../_shared/errors.ts';
import { constantTimeEqual, routeSegments } from '../_shared/http.ts';
import type { Logger } from '../_shared/log.ts';
import { mapTwilioStatus, twilioSignature } from '../_shared/messaging/twilio.ts';

export interface MessageStatusDeps {
  rpc: Rpc;
  log: Logger;
  twilioAuthToken?: string;
  // The exact public URL Twilio calls; part of what Twilio signs.
  twilioCallbackUrl: string;
}

export function createMessageStatusHandler(deps: MessageStatusDeps) {
  return async (req: Request): Promise<Response> => {
    const [provider] = routeSegments(req, 'message-status');
    if (req.method !== 'POST' || provider !== 'twilio') throw new ApiError(404, 'not_found');
    if (!deps.twilioAuthToken) throw new ApiError(404, 'not_found');

    const params = new URLSearchParams(await req.text());
    const expected = await twilioSignature(deps.twilioAuthToken, deps.twilioCallbackUrl, params);
    if (!constantTimeEqual(req.headers.get('x-twilio-signature') ?? '', expected)) {
      throw new ApiError(403, 'invalid_signature');
    }

    const status = mapTwilioStatus(params.get('MessageStatus'));
    const messageSid = params.get('MessageSid');
    if (status && messageSid) {
      const error = params.get('ErrorCode')
        ? `twilio ${params.get('ErrorCode')}: ${params.get('ErrorMessage') ?? 'delivery failed'}`
        : null;
      const updated = await deps.rpc<number>('record_delivery_status', {
        p_provider: 'twilio',
        p_provider_message_id: messageSid,
        p_status: status,
        p_error: error,
      });
      if (!updated) deps.log.warn('delivery receipt for unknown message', { status });
    }
    return new Response(null, { status: 204 });
  };
}
