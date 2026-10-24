import { ApiError, fromDatabaseError } from '../_shared/errors.ts';
import { normalizePhone } from '../_shared/phone.ts';
import { bookingRequest, manageToken, parse, slotsQuery } from '../_shared/validation.ts';
import { assertEquals, assertRejects } from './helpers.ts';

const validBooking = {
  slug: 'salon-karim',
  service_id: '3f1c9a7e-2b4d-4c8e-9f6a-1d2e3f4a5b6c',
  start_at: '2027-01-12T09:30:00+01:00',
  full_name: '  Mehdi Ait Ali ',
  phone: '0551 23 45 67',
  email: '',
  channel: 'whatsapp',
};

Deno.test('a valid booking request is accepted and cleaned up', () => {
  const parsed = parse(bookingRequest, validBooking);
  assertEquals(parsed.full_name, 'Mehdi Ait Ali');
  assertEquals(parsed.email, undefined);
  assertEquals(parsed.staff_id, undefined);
});

Deno.test('booking requests with bad fields are rejected with 400', async () => {
  const cases: Record<string, unknown>[] = [
    { ...validBooking, slug: 'Bad Slug!' },
    { ...validBooking, service_id: 'not-a-uuid' },
    { ...validBooking, start_at: 'tomorrow' },
    { ...validBooking, start_at: '2027-01-12T09:30:00' }, // no offset: ambiguous
    { ...validBooking, full_name: '' },
    { ...validBooking, full_name: 'x'.repeat(121) },
    { ...validBooking, email: 'not-an-email' },
    { ...validBooking, channel: 'pigeon' },
    { ...validBooking, website: 'http://spam' },
  ];
  for (const input of cases) {
    await assertRejects(
      () => Promise.resolve().then(() => parse(bookingRequest, input)),
      ApiError,
      'Invalid',
    );
  }
});

Deno.test('slot queries are limited to 31 days', () => {
  const base = { slug: 'salon-karim', service_id: validBooking.service_id };
  assertEquals(parse(slotsQuery, { ...base, from: '2027-01-01', to: '2027-01-31' }).to, '2027-01-31');
  for (const range of [{ from: '2027-01-01', to: '2027-02-15' }, { from: '2027-01-10', to: '2027-01-01' }]) {
    try {
      parse(slotsQuery, { ...base, ...range });
      throw new Error('should have failed');
    } catch (error) {
      assertEquals((error as ApiError).status, 400);
    }
  }
});

Deno.test('manage tokens must look like tokens', () => {
  assertEquals(parse(manageToken, 'A'.repeat(43)), 'A'.repeat(43));
  for (const bad of ['short', 'has spaces in it and is long enough', '../../etc/passwd/../../../../']) {
    try {
      parse(manageToken, bad);
      throw new Error('should have failed');
    } catch (error) {
      assertEquals((error as ApiError).code, 'invalid_request');
    }
  }
});

Deno.test('phones are normalised to E.164 using the business country', () => {
  assertEquals(normalizePhone('0551 23 45 67', 'DZ'), '+213551234567');
  assertEquals(normalizePhone('0661234567', 'dz'), '+213661234567');
  assertEquals(normalizePhone('+33 6 12 34 56 78', 'DZ'), '+33612345678');
  assertEquals(normalizePhone('06 12 34 56 78', 'FR'), '+33612345678');
  assertEquals(normalizePhone('12', 'DZ'), null);
  assertEquals(normalizePhone('', 'DZ'), null);
});

Deno.test('database rule errors map to HTTP statuses', () => {
  const map = (message: string, code = 'P0001') => fromDatabaseError({ code, message });
  assertEquals(map('slot_unavailable').status, 409);
  assertEquals(map('invalid_token').status, 404);
  assertEquals(map('business_not_found').status, 404);
  assertEquals(map('booking_disabled').status, 403);
  assertEquals(map('phone_required').status, 400);
  assertEquals(map('not_authorized').status, 403);
  assertEquals(map('boom', '23514').code, 'invalid_request');
  assertEquals(map('conflicting key value violates exclusion constraint', '23P01').code, 'slot_unavailable');
  const internal = map('relation does not exist', '42P01');
  assertEquals(internal.status, 500);
  assertEquals(internal.code, 'internal_error');
});
