import { z } from './deps.ts';
import { ApiError } from './errors.ts';

// Input schemas for every public endpoint. The database validates again
// (domains, CHECK constraints); this layer gives clear 400s early and keeps
// junk away from the RPCs.

const emptyToUndefined = (value: string | undefined) => (value === '' ? undefined : value);

export const slug = z.string().trim().toLowerCase().regex(/^[a-z0-9][a-z0-9-]{1,46}[a-z0-9]$/);
export const uuid = z.uuid();
export const isoDate = z.iso.date();
export const isoDateTime = z.iso.datetime({ offset: true });
export const manageToken = z.string().regex(/^[A-Za-z0-9_-]{20,200}$/);

export const slotsQuery = z
  .object({
    slug,
    service_id: uuid,
    staff_id: uuid.optional(),
    from: isoDate,
    to: isoDate,
  })
  .refine((q) => q.to >= q.from, { message: 'to must not be before from', path: ['to'] })
  .refine((q) => daysBetween(q.from, q.to) <= 31, { message: 'at most 31 days', path: ['to'] });

export const manageSlotsQuery = z
  .object({ from: isoDate, to: isoDate })
  .refine((q) => q.to >= q.from && daysBetween(q.from, q.to) <= 31, { message: 'invalid range', path: ['to'] });

export const bookingRequest = z.object({
  slug,
  service_id: uuid,
  staff_id: uuid.nullish(),
  start_at: isoDateTime,
  full_name: z.string().trim().min(1).max(120),
  phone: z.string().trim().max(32).optional().transform(emptyToUndefined),
  email: z.union([z.literal(''), z.email().max(254)]).optional().transform(emptyToUndefined),
  channel: z.enum(['sms', 'whatsapp', 'email', 'none']),
  language: z.enum(['en', 'fr', 'ar']).optional(),
  note: z.string().trim().max(1000).optional().transform(emptyToUndefined),
  // Honeypot: a hidden field people never fill in. Bots do.
  website: z.string().max(0).optional(),
});

export const cancelRequest = z.object({
  reason: z.string().trim().max(500).optional().transform(emptyToUndefined),
});

export const rescheduleRequest = z.object({
  start_at: isoDateTime,
  staff_id: uuid.nullish(),
});

export function parse<S extends z.ZodType>(schema: S, input: unknown): z.infer<S> {
  const result = schema.safeParse(input);
  if (!result.success) {
    const field = result.error.issues[0]?.path.join('.') || 'request';
    throw new ApiError(400, 'invalid_request', `Invalid ${field}.`);
  }
  return result.data;
}

function daysBetween(from: string, to: string): number {
  return (Date.parse(`${to}T00:00:00Z`) - Date.parse(`${from}T00:00:00Z`)) / 86_400_000;
}
