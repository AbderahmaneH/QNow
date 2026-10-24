// Errors returned to clients as { error: { code, message } }.
//
// Database business-rule errors are raised as Postgres P0001 with a stable
// machine-readable code in `message` (see private.fail). The apps translate
// the code; `message` here is an English fallback.

export class ApiError extends Error {
  constructor(
    readonly status: number,
    readonly code: string,
    message?: string,
  ) {
    super(message ?? code);
  }
}

export interface PostgrestLikeError {
  code?: string;
  message?: string;
  details?: string;
}

const NOT_FOUND = new Set([
  'business_not_found',
  'service_not_found',
  'appointment_not_found',
  'customer_not_found',
  'invalid_token',
]);
const CONFLICT = new Set([
  'slot_unavailable',
  'appointment_not_active',
  'cancellation_window_passed',
  'too_many_active_bookings',
]);
const UNAVAILABLE = new Set(['booking_disabled', 'subscription_inactive', 'plan_limit_appointments']);

export function fromDatabaseError(error: PostgrestLikeError): ApiError {
  const code = error.message ?? 'database_error';
  if (error.code === 'P0001') {
    const detail = error.details || undefined;
    if (NOT_FOUND.has(code)) return new ApiError(404, code, detail);
    if (CONFLICT.has(code)) return new ApiError(409, code, detail);
    if (UNAVAILABLE.has(code)) return new ApiError(403, code, detail);
    if (code === 'not_authorized') return new ApiError(403, code, detail);
    return new ApiError(400, code, detail);
  }
  // Constraint violations from bad input (domains, CHECKs, invalid enum).
  if (error.code === '23514' || error.code === '22P02' || error.code === '22007' || error.code === '22008') {
    return new ApiError(400, 'invalid_request', 'Some values are not valid.');
  }
  if (error.code === '23P01') return new ApiError(409, 'slot_unavailable');
  return new ApiError(500, 'internal_error', 'Something went wrong. Please try again.');
}
