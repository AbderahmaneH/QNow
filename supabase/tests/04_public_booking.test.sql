-- Public booking page and customer manage links (as called by Edge Functions).
begin;
create extension if not exists pgtap with schema extensions;
select plan(24);

insert into auth.users (id, email, aud, role, email_confirmed_at) values
  ('a1111111-1111-4111-8111-111111111111', 'owner@test.local', 'authenticated', 'authenticated', now());

select set_config('request.jwt.claims', '{"sub":"a1111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
select public.create_business(
  p_name => 'Public Test', p_business_type => 'barber', p_timezone => 'Africa/Algiers',
  p_currency => 'DZD', p_country_code => 'DZ', p_language => 'fr', p_slug => 'pub-test',
  p_hours => (select jsonb_agg(jsonb_build_object('weekday', d, 'opens_at', '08:00', 'closes_at', '20:00'))
                from generate_series(0, 6) d));
select set_config('request.jwt.claims', '', true);

select set_config('test.biz', (select id::text from public.businesses where slug = 'pub-test'), true);
select set_config('test.service',
  (select id::text from public.services where business_id = current_setting('test.biz')::uuid and sort_order = 1), true);
select set_config('test.day', ((now() at time zone 'Africa/Algiers')::date + 3)::text, true);

create function pg_temp.at(p_time text) returns timestamptz language sql as $$
  select (current_setting('test.day')::date + p_time::time) at time zone 'Africa/Algiers'
$$;
create function pg_temp.book(p_time text, p_name text, p_phone text, p_channel text default 'sms',
                             p_email text default null)
returns jsonb language sql as $$
  select public.public_create_booking('pub-test', current_setting('test.service')::uuid, pg_temp.at(p_time),
                                      p_name, p_phone, p_email, p_channel::public.reminder_channel, 'ar')
$$;
grant execute on function pg_temp.at(text), pg_temp.book(text, text, text, text, text) to service_role;

set local role service_role;

-- Page data
select is(public.public_get_business('pub-test') -> 'business' ->> 'name', 'Public Test',
  'the booking page gets the business profile');
select is(jsonb_array_length(public.public_get_business('pub-test') -> 'services'), 4,
  'the booking page lists the bookable services (barber presets)');
select is(public.public_get_business('PUB-TEST') -> 'business' ->> 'slug', 'pub-test', 'slugs are case-insensitive');
select is(public.public_get_business('no-such-business'), null, 'unknown slug returns null');
select ok(exists (select 1 from public.public_get_slots('pub-test', current_setting('test.service')::uuid,
                                                         current_setting('test.day')::date, current_setting('test.day')::date)
                   where start_at = pg_temp.at('10:00')),
  '10:00 is offered on the test day');

-- Booking
select set_config('test.booking', pg_temp.book('10:00', 'Amel', '+213550003333')::text, true);
select is(current_setting('test.booking')::jsonb -> 'appointment' ->> 'status', 'confirmed',
  'a public booking is confirmed straight away when auto-confirm is on');
select ok(length(current_setting('test.booking')::jsonb ->> 'manage_token') >= 40,
  'the booking returns a long random manage token');
select is((select source::text from public.appointments
            where id = (current_setting('test.booking')::jsonb -> 'appointment' ->> 'id')::uuid),
  'public', 'the appointment is marked as booked online');
select throws_ok($$ select pg_temp.book('10:00', 'Other', '+213550004444') $$, 'P0001', 'slot_unavailable',
  'the same slot cannot be booked twice');
select throws_ok($$ select pg_temp.book('03:00', 'Night', '+213550005555') $$, 'P0001', 'slot_unavailable',
  'a time outside opening hours is rejected');
select throws_ok($$ select pg_temp.book('12:00', 'No phone', null, 'sms', 'nophone@test.local') $$, 'P0001', 'phone_required',
  'SMS reminders need a phone number');
select throws_ok($$ select pg_temp.book('12:00', 'Nobody', null, 'none') $$, 'P0001', 'contact_required',
  'a booking needs a phone number or an email');

select lives_ok($$ select pg_temp.book('14:00', 'Amel again', '+213550003333') $$,
  'a returning customer can book again');
select is((select count(*)::int from public.customers
            where business_id = current_setting('test.biz')::uuid and phone = '+213550003333'),
  1, '... and is recognised by phone instead of duplicated');
select is((select full_name from public.customers
            where business_id = current_setting('test.biz')::uuid and phone = '+213550003333'),
  'Amel', '... without overwriting the name the business already has');
select lives_ok($$ select pg_temp.book('15:00', 'Amel', '+213550003333') $$, 'third upcoming booking allowed');
select throws_ok($$ select pg_temp.book('16:00', 'Amel', '+213550003333') $$, 'P0001', 'too_many_active_bookings',
  'one phone number cannot hoard the calendar');

-- Manage link
select is(public.manage_get_appointment(current_setting('test.booking')::jsonb ->> 'manage_token') ->> 'can_cancel',
  'true', 'the manage link shows the booking and allows cancelling');
select throws_ok($$ select public.manage_get_appointment('this-token-does-not-exist-anywhere') $$,
  'P0001', 'invalid_token', 'an unknown token is rejected');
select isnt(public.manage_confirm(current_setting('test.booking')::jsonb ->> 'manage_token') ->> 'customer_confirmed_at',
  null, 'the customer can confirm they will come');
select is(
  public.manage_reschedule(current_setting('test.booking')::jsonb ->> 'manage_token', pg_temp.at('11:00')) ->> 'start_at',
  to_jsonb(pg_temp.at('11:00')) #>> '{}',
  'the customer can reschedule to another free slot');
select is(public.manage_cancel(current_setting('test.booking')::jsonb ->> 'manage_token', 'Sick') ->> 'status',
  'cancelled', 'the customer can cancel');
select is((select actor from public.appointment_status_history
            where appointment_id = (current_setting('test.booking')::jsonb -> 'appointment' ->> 'id')::uuid
            order by id desc limit 1),
  'customer', 'the status history records that the customer cancelled');

-- Too late to cancel online.
reset role;
update public.businesses set cancellation_notice_minutes = 10080 where id = current_setting('test.biz')::uuid;
set local role service_role;
select throws_ok(
  format($$ select public.manage_cancel(%L) $$,
         (select public.issue_manage_token(a.id) from public.appointments a
           where a.business_id = current_setting('test.biz')::uuid and a.status = 'confirmed' limit 1)),
  'P0001', 'cancellation_window_passed',
  'cancelling inside the notice period must go through the business');

reset role;
select * from finish();
rollback;
