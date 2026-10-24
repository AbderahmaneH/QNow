import { createDispatchHandler } from '../dispatch-reminders/handler.ts';
import { ApiError } from '../_shared/errors.ts';
import { serveJson } from '../_shared/http.ts';
import { twilioSignature } from '../_shared/messaging/twilio.ts';
import { createManageBookingHandler } from '../manage-booking/handler.ts';
import { createMessageStatusHandler } from '../message-status/handler.ts';
import { createPublicBookingHandler } from '../public-booking/handler.ts';
import { assertEquals, fakeRpc, recordingProvider, request, silentLog } from './helpers.ts';

const cors = { allowedOrigins: ['https://book.example.com'] };
const page = { business: { id: 'biz-1', country_code: 'DZ', accepting_bookings: true }, services: [], staff: [] };
const serviceId = '3f1c9a7e-2b4d-4c8e-9f6a-1d2e3f4a5b6c';
const token = 'tok_abcdefghijklmnopqrstuvwxyz0123456789';

function publicApp(rpcHandlers: Record<string, unknown> = {}) {
  const rpc = fakeRpc({ check_rate_limit: true, public_get_business: page, ...rpcHandlers });
  const app = serveJson(createPublicBookingHandler({ rpc, publicBookingUrl: 'https://book.example.com' }), {
    cors,
    log: silentLog,
  });
  return { rpc, app };
}

Deno.test('GET business returns the page and allows the booking site origin', async () => {
  const { app } = publicApp();
  const res = await app(
    request('public-booking/business/salon-karim', { headers: { origin: 'https://book.example.com' } }),
  );
  assertEquals(res.status, 200);
  assertEquals(res.headers.get('access-control-allow-origin'), 'https://book.example.com');
  assertEquals((await res.json()).business.id, 'biz-1');
});

Deno.test('other origins get no CORS grant; preflight is answered', async () => {
  const { app } = publicApp();
  const res = await app(
    request('public-booking/business/salon-karim', { headers: { origin: 'https://evil.example' } }),
  );
  assertEquals(res.headers.get('access-control-allow-origin'), null);
  const preflight = await app(
    request('public-booking/book', { method: 'OPTIONS', headers: { origin: 'https://book.example.com' } }),
  );
  assertEquals(preflight.status, 204);
});

Deno.test('unknown business is a 404 with a machine-readable code', async () => {
  const { app } = publicApp({ public_get_business: null });
  const res = await app(request('public-booking/business/nobody-here'));
  assertEquals(res.status, 404);
  assertEquals((await res.json()).error.code, 'business_not_found');
});

Deno.test('booking normalises the phone with the business country and returns the manage URL', async () => {
  const { app, rpc } = publicApp({
    public_create_booking: { appointment: { id: 'appt-1', status: 'confirmed' }, manage_token: token },
  });
  const res = await app(request('public-booking/book', {
    method: 'POST',
    json: {
      slug: 'salon-karim',
      service_id: serviceId,
      start_at: '2027-01-12T09:30:00+01:00',
      full_name: 'Mehdi',
      phone: '0551 23 45 67',
      channel: 'sms',
      language: 'fr',
    },
  }));
  assertEquals(res.status, 201);
  const body = await res.json();
  assertEquals(body.manage_url, `https://book.example.com/m/${token}`);
  const call = rpc.calls.find((c) => c.fn === 'public_create_booking')!;
  assertEquals(call.args.p_phone, '+213551234567');
  assertEquals(call.args.p_staff_id, null);
  const limits = rpc.calls.filter((c) => c.fn === 'check_rate_limit').map((c) => String(c.args.p_key));
  assertEquals(limits.length, 1, 'no client IP in this request: only the per-phone limit applies');
  assertEquals(limits.some((k) => k.includes('213551234567')), false, 'phone numbers are hashed in rate-limit keys');
});

Deno.test('an invalid phone number is a 400 before anything is booked', async () => {
  const { app, rpc } = publicApp();
  const res = await app(request('public-booking/book', {
    method: 'POST',
    json: {
      slug: 'salon-karim',
      service_id: serviceId,
      start_at: '2027-01-12T09:30:00Z',
      full_name: 'M',
      phone: '123',
      channel: 'sms',
    },
  }));
  assertEquals(res.status, 400);
  assertEquals((await res.json()).error.code, 'invalid_phone');
  assertEquals(rpc.calls.some((c) => c.fn === 'public_create_booking'), false);
});

Deno.test('without a client IP, per-IP limits are skipped instead of shared', async () => {
  const { app, rpc } = publicApp();
  await app(request('public-booking/business/salon-karim'));
  assertEquals(rpc.calls.filter((c) => c.fn === 'check_rate_limit').length, 0);
  await app(
    request('public-booking/business/salon-karim', { headers: { 'x-forwarded-for': '203.0.113.7, 10.0.0.1' } }),
  );
  assertEquals(rpc.calls.find((c) => c.fn === 'check_rate_limit')?.args.p_key, 'read:203.0.113.7');
});

Deno.test('rate limits answer 429 with Retry-After', async () => {
  const { app } = publicApp({ check_rate_limit: false });
  const res = await app(
    request('public-booking/business/salon-karim', { headers: { 'x-forwarded-for': '203.0.113.7' } }),
  );
  assertEquals(res.status, 429);
  assertEquals(res.headers.get('retry-after'), '60');
});

Deno.test('database rule errors reach the client as their code', async () => {
  const { app } = publicApp({
    public_create_booking: new ApiError(409, 'slot_unavailable', 'That time is no longer available.'),
  });
  const res = await app(request('public-booking/book', {
    method: 'POST',
    json: {
      slug: 'salon-karim',
      service_id: serviceId,
      start_at: '2027-01-12T09:30:00Z',
      full_name: 'M',
      email: 'm@example.com',
      channel: 'email',
    },
  }));
  assertEquals(res.status, 409);
  assertEquals((await res.json()).error.code, 'slot_unavailable');
});

Deno.test('non-JSON bodies are refused', async () => {
  const { app } = publicApp();
  const res = await app(
    request('public-booking/book', { method: 'POST', body: 'slug=x', headers: { 'content-type': 'text/plain' } }),
  );
  assertEquals(res.status, 415);
});

Deno.test('manage endpoints read the token from the x-manage-token header', async () => {
  const rpc = fakeRpc({
    check_rate_limit: true,
    manage_get_appointment: { id: 'appt-1', can_cancel: true },
    manage_cancel: (args: Record<string, unknown>) => ({ id: 'appt-1', status: 'cancelled', reason: args.p_reason }),
  });
  const app = serveJson(createManageBookingHandler({ rpc }), { cors, log: silentLog });

  const missing = await app(request('manage-booking'));
  assertEquals(missing.status, 400);

  const read = await app(request('manage-booking', { headers: { 'x-manage-token': token } }));
  assertEquals((await read.json()).can_cancel, true);

  const cancel = await app(request('manage-booking/cancel', {
    method: 'POST',
    headers: { 'x-manage-token': token },
    json: { reason: '  sick  ' },
  }));
  assertEquals((await cancel.json()).reason, 'sick');
  assertEquals(rpc.calls.find((c) => c.fn === 'manage_cancel')?.args.p_token, token);
});

Deno.test('the dispatcher endpoint requires the cron secret', async () => {
  const rpc = fakeRpc({ claim_due_reminders: [] });
  const providers = {
    sms: recordingProvider('x'),
    whatsapp: recordingProvider('x'),
    email: recordingProvider('x'),
    push: recordingProvider('x'),
  };
  const app = serveJson(
    createDispatchHandler({ rpc, providers, publicBookingUrl: 'https://b', log: silentLog, cronSecret: 'right' }),
    { cors: { allowedOrigins: [] }, log: silentLog },
  );
  assertEquals(
    (await app(request('dispatch-reminders', { method: 'POST', headers: { 'x-cron-secret': 'wrong' } }))).status,
    401,
  );
  const ok = await app(request('dispatch-reminders', { method: 'POST', headers: { 'x-cron-secret': 'right' } }));
  assertEquals(await ok.json(), { claimed: 0, sent: 0, retrying: 0, failed: 0 });
});

Deno.test('twilio delivery receipts are accepted only with a valid signature', async () => {
  const url = 'https://ref.supabase.co/functions/v1/message-status/twilio';
  const rpc = fakeRpc({ record_delivery_status: 1 });
  const app = serveJson(
    createMessageStatusHandler({ rpc, log: silentLog, twilioAuthToken: 'secret', twilioCallbackUrl: url }),
    { cors: { allowedOrigins: [] }, log: silentLog },
  );
  const params = new URLSearchParams({ MessageSid: 'SM1', MessageStatus: 'delivered' });
  const form = { 'content-type': 'application/x-www-form-urlencoded' };

  const forged = await app(request('message-status/twilio', {
    method: 'POST',
    body: params.toString(),
    headers: { ...form, 'x-twilio-signature': 'forged' },
  }));
  assertEquals(forged.status, 403);
  assertEquals(rpc.calls.length, 0);

  const signed = await app(request('message-status/twilio', {
    method: 'POST',
    body: params.toString(),
    headers: { ...form, 'x-twilio-signature': await twilioSignature('secret', url, params) },
  }));
  assertEquals(signed.status, 204);
  assertEquals(rpc.calls[0].args, {
    p_provider: 'twilio',
    p_provider_message_id: 'SM1',
    p_status: 'delivered',
    p_error: null,
  });
});
