-- Atomic schedule and assignment edits from the team app.
begin;
create extension if not exists pgtap with schema extensions;
select plan(9);

insert into auth.users (id, email, aud, role, email_confirmed_at) values
  ('a1111111-1111-4111-8111-111111111111', 'owner@test.local', 'authenticated', 'authenticated', now()),
  ('c3333333-3333-4333-8333-333333333333', 'staff@test.local', 'authenticated', 'authenticated', now()),
  ('b2222222-2222-4222-8222-222222222222', 'other@test.local', 'authenticated', 'authenticated', now());

select set_config('request.jwt.claims', '{"sub":"a1111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
select set_config('test.biz', (public.create_business(
  p_name => 'Schedule Test', p_business_type => 'barber', p_timezone => 'Africa/Algiers',
  p_currency => 'DZD', p_country_code => 'DZ')).id::text, true);
select set_config('request.jwt.claims', '{"sub":"b2222222-2222-4222-8222-222222222222","role":"authenticated"}', true);
select set_config('test.other', (public.create_business(
  p_name => 'Other Test', p_business_type => 'salon', p_timezone => 'Africa/Algiers',
  p_currency => 'DZD', p_country_code => 'DZ')).id::text, true);
select set_config('request.jwt.claims', '', true);

insert into public.memberships (business_id, user_id, role)
values (current_setting('test.biz')::uuid, 'c3333333-3333-4333-8333-333333333333', 'staff');
select set_config('test.staff', (select id::text from public.staff where business_id = current_setting('test.biz')::uuid), true);
select set_config('test.foreign_service',
  (select id::text from public.services where business_id = current_setting('test.other')::uuid limit 1), true);

select set_config('request.jwt.claims', '{"sub":"a1111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
set local role authenticated;

select lives_ok(
  $$ select public.set_business_hours(current_setting('test.biz')::uuid,
       '[{"weekday":1,"opens_at":"08:00","closes_at":"12:00"},{"weekday":1,"opens_at":"14:00","closes_at":"18:00"}]') $$,
  'the owner replaces the opening hours in one call');
select results_eq(
  $$ select weekday::int, opens_at::text from public.business_hours
      where business_id = current_setting('test.biz')::uuid order by weekday, opens_at $$,
  $$ values (1, '08:00:00'), (1, '14:00:00') $$,
  '... and only the new hours remain');
select throws_ok(
  $$ select public.set_business_hours(current_setting('test.biz')::uuid,
       '[{"weekday":2,"opens_at":"08:00","closes_at":"12:00"},{"weekday":2,"opens_at":"11:00","closes_at":"15:00"}]') $$,
  '23P01', null, 'overlapping hours are rejected');
select is((select count(*)::int from public.business_hours where business_id = current_setting('test.biz')::uuid), 2,
  '... and the failed save leaves the previous hours untouched');

select lives_ok(
  $$ select public.set_staff_schedule(current_setting('test.staff')::uuid,
       '[{"weekday":1,"starts_at":"09:00","ends_at":"13:00"}]',
       '[{"weekday":1,"starts_at":"11:00","ends_at":"11:15","label":"Pause"}]') $$,
  'the owner sets personal hours and breaks');
select lives_ok(
  $$ select public.set_staff_services(current_setting('test.staff')::uuid,
       (select array_agg(id) from public.services
         where business_id = current_setting('test.biz')::uuid and sort_order <= 2)) $$,
  'the owner sets which services a person performs');
select is((select count(*)::int from public.staff_services where staff_id = current_setting('test.staff')::uuid), 2,
  '... replacing the previous assignment');
select throws_ok(
  format($$ select public.set_staff_services(%L, array[%L]::uuid[]) $$,
         current_setting('test.staff'), current_setting('test.foreign_service')),
  '23503', null, 'a service from another business cannot be assigned');
reset role;

select set_config('request.jwt.claims', '{"sub":"c3333333-3333-4333-8333-333333333333","role":"authenticated"}', true);
set local role authenticated;
select throws_ok(
  $$ select public.set_business_hours(current_setting('test.biz')::uuid, '[]') $$,
  'P0001', 'not_authorized', 'staff members cannot change opening hours');
reset role;

select * from finish();
rollback;
