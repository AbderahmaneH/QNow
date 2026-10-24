-- Double booking is impossible at the database level, buffers included.
begin;
create extension if not exists pgtap with schema extensions;
select plan(13);

insert into auth.users (id, email, aud, role, email_confirmed_at) values
  ('a1111111-1111-4111-8111-111111111111', 'owner@test.local', 'authenticated', 'authenticated', now());

select set_config('request.jwt.claims', '{"sub":"a1111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
select public.create_business(
  p_name => 'Double Booking Test', p_business_type => 'barber', p_timezone => 'Africa/Algiers',
  p_currency => 'DZD', p_country_code => 'DZ', p_slug => 'dbl-test', p_with_presets => false,
  p_hours => '[{"weekday":0,"opens_at":"08:00","closes_at":"20:00"},{"weekday":1,"opens_at":"08:00","closes_at":"20:00"},
               {"weekday":2,"opens_at":"08:00","closes_at":"20:00"},{"weekday":3,"opens_at":"08:00","closes_at":"20:00"},
               {"weekday":4,"opens_at":"08:00","closes_at":"20:00"},{"weekday":5,"opens_at":"08:00","closes_at":"20:00"},
               {"weekday":6,"opens_at":"08:00","closes_at":"20:00"}]');
select set_config('request.jwt.claims', '', true);

-- 30-minute service with a 10-minute clean-up buffer; two staff members.
do $$
declare
  v_biz uuid := (select id from public.businesses where slug = 'dbl-test');
  v_service uuid;
  v_s2 uuid;
begin
  insert into public.services (business_id, name, duration_minutes, buffer_after_minutes, price_cents)
  values (v_biz, 'Cut', 30, 10, 100000) returning id into v_service;
  insert into public.staff (business_id, display_name) values (v_biz, 'Second') returning id into v_s2;
  insert into public.staff_services (business_id, staff_id, service_id)
  select v_biz, s.id, v_service from public.staff s where s.business_id = v_biz;
  insert into public.customers (business_id, full_name, phone) values (v_biz, 'Client', '+213550001111');

  perform set_config('test.biz', v_biz::text, true);
  perform set_config('test.service', v_service::text, true);
  perform set_config('test.s1', (select id::text from public.staff where business_id = v_biz and user_id is not null), true);
  perform set_config('test.s2', v_s2::text, true);
  perform set_config('test.customer', (select id::text from public.customers where business_id = v_biz), true);
end;
$$;

-- Local wall-clock time on a day three days from now, in the business timezone.
create function pg_temp.at(p_time text) returns timestamptz language sql as $$
  select (((now() at time zone 'Africa/Algiers')::date + 3) + p_time::time) at time zone 'Africa/Algiers'
$$;
create function pg_temp.book(p_time text, p_staff text) returns public.appointments language sql as $$
  select * from public.book_appointment(current_setting('test.biz')::uuid, current_setting('test.service')::uuid,
                                        current_setting('test.customer')::uuid, pg_temp.at(p_time),
                                        nullif(p_staff, '')::uuid)
$$;
grant execute on function pg_temp.at(text), pg_temp.book(text, text) to authenticated;

select set_config('request.jwt.claims', '{"sub":"a1111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
set local role authenticated;

select ok(set_config('test.first', (pg_temp.book('10:00', current_setting('test.s1'))).id::text, true) <> '',
  'booking staff 1 at 10:00 succeeds');
select throws_ok($$ select pg_temp.book('10:15', current_setting('test.s1')) $$, 'P0001', 'slot_unavailable',
  'an overlapping booking for the same staff member is rejected');
select throws_ok($$ select pg_temp.book('10:35', current_setting('test.s1')) $$, 'P0001', 'slot_unavailable',
  'a booking inside the previous appointment''s clean-up buffer is rejected');
select ok(set_config('test.adjacent', (pg_temp.book('10:40', current_setting('test.s1'))).id::text, true) <> '',
  'a booking that starts exactly when the buffer ends is accepted');
select lives_ok($$ select pg_temp.book('10:00', current_setting('test.s2')) $$,
  'another staff member can take the same time');

reset role;
select throws_ok(
  $$ insert into public.appointments (business_id, staff_id, service_id, customer_id, status, start_at, end_at, currency)
     values (current_setting('test.biz')::uuid, current_setting('test.s1')::uuid, current_setting('test.service')::uuid,
             current_setting('test.customer')::uuid, 'confirmed', pg_temp.at('10:05'), pg_temp.at('10:20'), 'DZD') $$,
  '23P01', null,
  'even a direct insert that bypasses the RPCs cannot double book (exclusion constraint)');
set local role authenticated;

select pg_temp.book('11:30', current_setting('test.s1'));
select is((pg_temp.book('11:30', '')).staff_id, current_setting('test.s2')::uuid,
  '"any staff" picks the person who is still free');
select throws_ok($$ select pg_temp.book('11:30', '') $$, 'P0001', 'slot_unavailable',
  '"any staff" fails when everyone is busy');

update public.appointments set status = 'cancelled' where id = current_setting('test.first')::uuid;
select ok(set_config('test.rebooked', (pg_temp.book('10:00', current_setting('test.s1'))).id::text, true) <> '',
  'cancelling frees the slot');

reset role;
select throws_ok(
  $$ update public.appointments set status = 'confirmed' where id = current_setting('test.first')::uuid $$,
  '23P01', null,
  'a cancelled appointment cannot be restored into a slot someone else took');
set local role authenticated;

update public.appointments set status = 'no_show' where id = current_setting('test.rebooked')::uuid;
select lives_ok($$ select pg_temp.book('10:00', current_setting('test.s1')) $$,
  'completed / no-show appointments no longer block the calendar');

select throws_ok(
  $$ select public.reschedule_appointment(current_setting('test.adjacent')::uuid, pg_temp.at('10:20')) $$,
  'P0001', 'slot_unavailable',
  'rescheduling into a taken slot is rejected');
select is(
  (select end_at - start_at
     from public.reschedule_appointment(current_setting('test.adjacent')::uuid, pg_temp.at('15:00'))),
  interval '30 minutes',
  'rescheduling to a free time works and keeps the duration');

reset role;
select * from finish();
rollback;
