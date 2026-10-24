-- Tenant isolation: no business can read or change another business's data.
begin;
create extension if not exists pgtap with schema extensions;
select plan(27);

-- -----------------------------------------------------------------------------
-- Fixtures: businesses A and B (each with data in every tenant table), a staff
-- member of A, an outsider with no business, and a platform admin.
-- -----------------------------------------------------------------------------
insert into auth.users (id, email, aud, role, email_confirmed_at, raw_user_meta_data) values
  ('a1111111-1111-4111-8111-111111111111', 'owner-a@test.local', 'authenticated', 'authenticated', now(), '{"full_name":"Owner A"}'),
  ('b2222222-2222-4222-8222-222222222222', 'owner-b@test.local', 'authenticated', 'authenticated', now(), '{"full_name":"Owner B"}'),
  ('c3333333-3333-4333-8333-333333333333', 'staff-a@test.local', 'authenticated', 'authenticated', now(), '{"full_name":"Staff A"}'),
  ('d4444444-4444-4444-8444-444444444444', 'outsider@test.local', 'authenticated', 'authenticated', now(), '{}'),
  ('e5555555-5555-4555-8555-555555555555', 'admin@test.local', 'authenticated', 'authenticated', now(), '{}');
insert into public.platform_admins (user_id) values ('e5555555-5555-4555-8555-555555555555');

select set_config('request.jwt.claims', '{"sub":"a1111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
select public.create_business(p_name => 'Test A', p_business_type => 'barber', p_timezone => 'Africa/Algiers',
                              p_currency => 'DZD', p_country_code => 'DZ', p_slug => 'test-a');
select set_config('request.jwt.claims', '{"sub":"b2222222-2222-4222-8222-222222222222","role":"authenticated"}', true);
select public.create_business(p_name => 'Test B', p_business_type => 'clinic', p_timezone => 'Europe/Paris',
                              p_currency => 'EUR', p_country_code => 'FR', p_slug => 'test-b');
select set_config('request.jwt.claims', '', true);

select set_config('test.a', (select id::text from public.businesses where slug = 'test-a'), true);
select set_config('test.b', (select id::text from public.businesses where slug = 'test-b'), true);
select set_config('test.b_service',
                  (select s.id::text from public.services s join public.businesses b on b.id = s.business_id
                    where b.slug = 'test-b' order by s.sort_order limit 1), true);

insert into public.memberships (business_id, user_id, role)
values (current_setting('test.a')::uuid, 'c3333333-3333-4333-8333-333333333333', 'staff');

-- Give both businesses a row in every remaining tenant table.
do $$
declare
  v_biz uuid;
  v_staff uuid;
  v_service uuid;
  v_customer uuid;
  v_appt public.appointments;
begin
  foreach v_biz in array array[current_setting('test.a')::uuid, current_setting('test.b')::uuid] loop
    select id into v_staff from public.staff where business_id = v_biz limit 1;
    select id into v_service from public.services where business_id = v_biz order by sort_order limit 1;
    insert into public.staff_hours (business_id, staff_id, weekday, starts_at, ends_at)
      values (v_biz, v_staff, 1, '09:00', '17:00');
    insert into public.staff_breaks (business_id, staff_id, weekday, starts_at, ends_at)
      values (v_biz, v_staff, 1, '12:00', '13:00');
    insert into public.staff_time_off (business_id, staff_id, starts_at, ends_at)
      values (v_biz, v_staff, now() + interval '30 days', now() + interval '31 days');
    insert into public.business_closures (business_id, starts_on, ends_on)
      values (v_biz, current_date + 40, current_date + 40);
    insert into public.invitations (business_id, email) values (v_biz, 'new-' || left(v_biz::text, 8) || '@test.local');
    insert into public.customers (business_id, full_name, phone, reminder_channel)
      values (v_biz, 'Customer', '+213550009999', 'sms')
      returning id into v_customer;
    v_appt := private.create_appointment(v_biz, v_service, v_customer, now() + interval '3 days', v_staff, 'app', false);
    -- One finished send attempt, so reminder_attempts has a row too.
    update public.reminders set status = 'sending', attempts = 1
     where appointment_id = v_appt.id and kind = 'booking_confirmed';
    perform public.complete_reminder(r.id, true, 'console', 'msg-' || r.id)
       from public.reminders r where r.appointment_id = v_appt.id and kind = 'booking_confirmed';
  end loop;
end;
$$;

select set_config('test.b_customer',
                  (select id::text from public.customers where business_id = current_setting('test.b')::uuid), true);

-- Every tenant table, filtered to business B. As a superuser this sees B's rows.
create function pg_temp.rows_of_b()
returns table (tbl text)
language sql
as $$
  select 'businesses' from public.businesses where id = current_setting('test.b')::uuid
  union all select 'memberships' from public.memberships where business_id = current_setting('test.b')::uuid
  union all select 'services' from public.services where business_id = current_setting('test.b')::uuid
  union all select 'staff' from public.staff where business_id = current_setting('test.b')::uuid
  union all select 'staff_services' from public.staff_services where business_id = current_setting('test.b')::uuid
  union all select 'business_hours' from public.business_hours where business_id = current_setting('test.b')::uuid
  union all select 'staff_hours' from public.staff_hours where business_id = current_setting('test.b')::uuid
  union all select 'staff_breaks' from public.staff_breaks where business_id = current_setting('test.b')::uuid
  union all select 'staff_time_off' from public.staff_time_off where business_id = current_setting('test.b')::uuid
  union all select 'business_closures' from public.business_closures where business_id = current_setting('test.b')::uuid
  union all select 'invitations' from public.invitations where business_id = current_setting('test.b')::uuid
  union all select 'customers' from public.customers where business_id = current_setting('test.b')::uuid
  union all select 'appointments' from public.appointments where business_id = current_setting('test.b')::uuid
  union all select 'appointment_status_history' from public.appointment_status_history where business_id = current_setting('test.b')::uuid
  union all select 'subscriptions' from public.subscriptions where business_id = current_setting('test.b')::uuid
  union all select 'usage_counters' from public.usage_counters where business_id = current_setting('test.b')::uuid
  union all select 'reminders' from public.reminders where business_id = current_setting('test.b')::uuid
  union all select 'reminder_attempts' from public.reminder_attempts where business_id = current_setting('test.b')::uuid
$$;
grant execute on function pg_temp.rows_of_b() to authenticated;

select is(
  (select count(distinct tbl)::int from pg_temp.rows_of_b()), 18,
  'fixture: business B has rows in all 18 tenant tables'
);

-- -----------------------------------------------------------------------------
-- Owner of A
-- -----------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"a1111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
set local role authenticated;

select results_eq($$ select slug from public.businesses $$, $$ values ('test-a') $$,
  'owner A sees only business A');
select is_empty($$ select * from pg_temp.rows_of_b() $$,
  'owner A sees no row of business B in any tenant table');
select results_eq(
  $$ with u as (update public.services set name = 'hacked' where business_id = current_setting('test.b')::uuid returning 1)
     select count(*)::int from u $$,
  $$ values (0) $$,
  'owner A cannot update business B''s services');
select results_eq(
  $$ with u as (update public.businesses set name = 'hacked' where id = current_setting('test.b')::uuid returning 1)
     select count(*)::int from u $$,
  $$ values (0) $$,
  'owner A cannot update business B');
select results_eq(
  $$ with d as (delete from public.business_hours where business_id = current_setting('test.b')::uuid returning 1)
     select count(*)::int from d $$,
  $$ values (0) $$,
  'owner A cannot delete business B''s hours');
select throws_ok(
  $$ insert into public.services (business_id, name, duration_minutes)
     values (current_setting('test.b')::uuid, 'Injected', 30) $$,
  '42501', null,
  'owner A cannot insert a service into business B');
-- RLS alone would allow this row (business_id is A); the composite foreign key
-- rejects the foreign service id. The id is read as superuser beforehand.
select throws_ok(
  format($$ insert into public.staff_services (business_id, staff_id, service_id)
            values (%L, (select id from public.staff where business_id = %L limit 1), %L) $$,
         current_setting('test.a'), current_setting('test.a'), current_setting('test.b_service')),
  '23503', null,
  'owner A cannot link A''s staff to a service id from business B');
select throws_ok(
  format($$ select public.book_appointment(%L, %L, %L, now() + interval '2 days') $$,
         current_setting('test.b'), current_setting('test.b_service'), current_setting('test.b_customer')),
  'P0001', 'not_authorized',
  'owner A cannot book into business B');
select throws_ok(
  format($$ select public.get_dashboard_stats(%L) $$, current_setting('test.b')),
  'P0001', 'not_authorized',
  'owner A cannot read business B''s dashboard');
select throws_ok(
  format($$ select * from public.get_available_slots(%L, %L, current_date, current_date + 1) $$,
         current_setting('test.b'), current_setting('test.b_service')),
  'P0001', 'not_authorized',
  'owner A cannot read business B''s availability');
select throws_ok(
  $$ insert into public.memberships (business_id, user_id, role)
     values (current_setting('test.b')::uuid, 'a1111111-1111-4111-8111-111111111111', 'owner') $$,
  '42501', null,
  'nobody can add themselves to a business directly');
select is(
  (select count(*)::int from public.profiles), 2,
  'owner A sees only profiles of their own team (self + staff)');
select throws_ok(
  $$ select * from public.appointment_tokens $$,
  '42501', null,
  'appointment tokens are not readable by app users');

reset role;

-- -----------------------------------------------------------------------------
-- Staff member of A
-- -----------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"c3333333-3333-4333-8333-333333333333","role":"authenticated"}', true);
set local role authenticated;

select ok((select count(*) from public.appointments) > 0, 'staff of A sees A''s appointments');
select is_empty($$ select * from pg_temp.rows_of_b() $$, 'staff of A sees nothing of business B');
select results_eq(
  $$ with u as (update public.services set name = 'renamed' returning 1) select count(*)::int from u $$,
  $$ values (0) $$,
  'staff cannot edit services (owner only)');
select results_eq(
  $$ with u as (update public.appointments set status = 'completed' returning 1) select count(*)::int from u $$,
  $$ values (1) $$,
  'staff can update appointment status');
select throws_ok(
  $$ update public.appointments set start_at = start_at + interval '1 hour' $$,
  '42501', null,
  'appointment times can only change through reschedule_appointment()');
select throws_ok(
  $$ insert into public.business_hours (business_id, weekday, opens_at, closes_at)
     values (current_setting('test.a')::uuid, 5, '09:00', '10:00') $$,
  '42501', null,
  'staff cannot change opening hours');

reset role;

-- -----------------------------------------------------------------------------
-- Outsider, anon, platform admin, service role
-- -----------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"d4444444-4444-4444-8444-444444444444","role":"authenticated"}', true);
set local role authenticated;
select is_empty($$ select id from public.businesses $$, 'a user without a business sees no businesses');
select is_empty($$ select id from public.appointments union all select id from public.customers $$,
  'a user without a business sees no appointments or customers');
reset role;

select set_config('request.jwt.claims', '{"role":"anon"}', true);
set local role anon;
select throws_ok($$ select * from public.businesses $$, '42501', null, 'anon cannot read businesses');
select throws_ok($$ select * from public.appointments $$, '42501', null, 'anon cannot read appointments');
select throws_ok($$ select public.public_get_business('test-a') $$, '42501', null,
  'anon cannot call the public booking RPCs directly (only the Edge Function can)');
reset role;

select set_config('request.jwt.claims', '{"sub":"e5555555-5555-4555-8555-555555555555","role":"authenticated"}', true);
set local role authenticated;
select ok((select count(*) from public.businesses where slug in ('test-a', 'test-b')) = 2,
  'a platform admin sees every business');
reset role;

select set_config('request.jwt.claims', '{"role":"service_role"}', true);
set local role service_role;
select ok(public.public_get_business('test-a') is not null, 'the service role can call public RPCs');
reset role;

select * from finish();
rollback;
