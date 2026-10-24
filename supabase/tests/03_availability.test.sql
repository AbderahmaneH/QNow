-- Availability engine: hours, breaks, time off, closures, buffers, public
-- rules, and correctness across daylight-saving changes.
begin;
create extension if not exists pgtap with schema extensions;
select plan(14);

insert into auth.users (id, email, aud, role, email_confirmed_at) values
  ('a1111111-1111-4111-8111-111111111111', 'algiers@test.local', 'authenticated', 'authenticated', now()),
  ('b2222222-2222-4222-8222-222222222222', 'paris@test.local', 'authenticated', 'authenticated', now());

-- Test day D = three days from now. Its weekday gets split hours 09-12 and 14-17.
select set_config('test.day', ((now() at time zone 'Africa/Algiers')::date + 3)::text, true);
select set_config('test.dow', extract(dow from current_setting('test.day')::date)::text, true);

select set_config('request.jwt.claims', '{"sub":"a1111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
select public.create_business(
  p_name => 'Availability Test', p_business_type => 'clinic', p_timezone => 'Africa/Algiers',
  p_currency => 'DZD', p_country_code => 'DZ', p_slug => 'avail-test', p_with_presets => false,
  p_hours => jsonb_build_array(
    jsonb_build_object('weekday', current_setting('test.dow')::int, 'opens_at', '09:00', 'closes_at', '12:00'),
    jsonb_build_object('weekday', current_setting('test.dow')::int, 'opens_at', '14:00', 'closes_at', '17:00')));
select set_config('request.jwt.claims', '', true);

do $$
declare
  v_biz uuid := (select id from public.businesses where slug = 'avail-test');
  v_day date := current_setting('test.day')::date;
  v_dow smallint := current_setting('test.dow')::smallint;
  v_s1 uuid := (select id from public.staff where business_id = v_biz);
  v_s2 uuid;
  v_service uuid;
  v_customer uuid;
begin
  update public.businesses set slot_interval_minutes = 30 where id = v_biz;
  update public.staff set display_name = 'S1' where id = v_s1;
  insert into public.staff (business_id, display_name) values (v_biz, 'S2') returning id into v_s2;
  insert into public.services (business_id, name, duration_minutes) values (v_biz, 'Visit', 60)
    returning id into v_service;
  insert into public.staff_services (business_id, staff_id, service_id) values (v_biz, v_s1, v_service), (v_biz, v_s2, v_service);
  insert into public.customers (business_id, full_name, phone) values (v_biz, 'P', '+213550002222')
    returning id into v_customer;

  -- S1: lunch 11:00-11:30, off 15:00-16:00 that day, booked 14:00-14:30.
  insert into public.staff_breaks (business_id, staff_id, weekday, starts_at, ends_at) values (v_biz, v_s1, v_dow, '11:00', '11:30');
  insert into public.staff_time_off (business_id, staff_id, starts_at, ends_at)
    values (v_biz, v_s1, (v_day + time '15:00') at time zone 'Africa/Algiers', (v_day + time '16:00') at time zone 'Africa/Algiers');
  insert into public.services (business_id, name, duration_minutes) values (v_biz, 'Quick', 30);
  insert into public.staff_services (business_id, staff_id, service_id)
    select v_biz, v_s1, id from public.services where business_id = v_biz and name = 'Quick';
  perform private.create_appointment(v_biz, (select id from public.services where business_id = v_biz and name = 'Quick'),
                                     v_customer, (v_day + time '14:00') at time zone 'Africa/Algiers', v_s1, 'app', false);

  -- S2: personal hours 10:00-13:00 that weekday (intersected with 09-12 / 14-17).
  insert into public.staff_hours (business_id, staff_id, weekday, starts_at, ends_at) values (v_biz, v_s2, v_dow, '10:00', '13:00');

  perform set_config('test.biz', v_biz::text, true);
  perform set_config('test.service', v_service::text, true);
end;
$$;

create function pg_temp.local_slots(p_public boolean, p_service text default 'Visit')
returns table (staff text, local_start text)
language sql
as $$
  select st.display_name, to_char(s.start_at at time zone 'Africa/Algiers', 'HH24:MI')
    from private.compute_slots(current_setting('test.biz')::uuid,
                               (select id from public.services
                                 where business_id = current_setting('test.biz')::uuid and name = p_service),
                               current_setting('test.day')::date, current_setting('test.day')::date,
                               null, p_public) s
    join public.staff st on st.id = s.staff_id
   order by 1, 2
$$;

select results_eq(
  $$ select local_start from pg_temp.local_slots(false) where staff = 'S1' $$,
  $$ values ('09:00'), ('09:30'), ('10:00'), ('16:00') $$,
  'S1: split hours minus lunch break, time off and an existing booking');
select results_eq(
  $$ select local_start from pg_temp.local_slots(false) where staff = 'S2' $$,
  $$ values ('10:00'), ('10:30'), ('11:00') $$,
  'S2: personal hours are intersected with opening hours');
select is(
  (select max(end_at - start_at) from private.compute_slots(current_setting('test.biz')::uuid,
     current_setting('test.service')::uuid, current_setting('test.day')::date, current_setting('test.day')::date)),
  interval '60 minutes',
  'each slot lasts the service duration');
select is_empty(
  $$ select * from private.compute_slots(current_setting('test.biz')::uuid, current_setting('test.service')::uuid,
                                         current_setting('test.day')::date + 1, current_setting('test.day')::date + 1) $$,
  'no slots on a weekday without opening hours');

-- Buffers. S1 is booked 14:00-14:30; a 30-minute service fits right after it...
select results_eq(
  $$ select local_start from pg_temp.local_slots(false, 'Quick') where staff = 'S1' $$,
  $$ values ('09:00'), ('09:30'), ('10:00'), ('10:30'), ('11:30'), ('14:30'), ('16:00'), ('16:30') $$,
  'a 30-minute service fits directly after an existing booking');
-- ...but not once it needs 30 minutes of preparation that would overlap that booking.
update public.services set buffer_before_minutes = 30
 where business_id = current_setting('test.biz')::uuid and name = 'Quick';
select results_eq(
  $$ select local_start from pg_temp.local_slots(false, 'Quick') where staff = 'S1' $$,
  $$ values ('09:00'), ('09:30'), ('10:00'), ('10:30'), ('11:30'), ('16:00'), ('16:30') $$,
  'a buffer before the service may not overlap another booking');
update public.services set buffer_before_minutes = 0
 where business_id = current_setting('test.biz')::uuid and name = 'Quick';

-- Closures remove the whole day.
insert into public.business_closures (business_id, starts_on, ends_on)
values (current_setting('test.biz')::uuid, current_setting('test.day')::date, current_setting('test.day')::date);
select is_empty($$ select * from pg_temp.local_slots(false) $$, 'a closure day has no slots');
delete from public.business_closures where business_id = current_setting('test.biz')::uuid;

-- Public booking page rules.
update public.staff set is_bookable = false where business_id = current_setting('test.biz')::uuid and display_name = 'S2';
select is_empty($$ select * from pg_temp.local_slots(true) where staff = 'S2' $$,
  'staff hidden from the public page get no public slots');
select isnt_empty($$ select * from pg_temp.local_slots(false) where staff = 'S2' $$,
  '... but the team app can still book them');
update public.businesses set max_advance_days = 1 where id = current_setting('test.biz')::uuid;
select is_empty($$ select * from pg_temp.local_slots(true) $$,
  'the public page does not offer slots beyond max_advance_days');
update public.businesses set max_advance_days = 60 where id = current_setting('test.biz')::uuid;
update public.services set is_public = false where id = current_setting('test.service')::uuid;
select throws_ok(
  $$ select * from pg_temp.local_slots(true) $$, 'P0001', 'service_not_found',
  'services marked not public cannot be booked online');

-- -----------------------------------------------------------------------------
-- Daylight saving: Paris opens 09:00-10:00 every day; a 60-minute service has
-- exactly one slot a day. 09:00 Paris is 08:00 UTC in winter, 07:00 in summer.
-- -----------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"b2222222-2222-4222-8222-222222222222","role":"authenticated"}', true);
select public.create_business(
  p_name => 'Paris DST', p_business_type => 'other', p_timezone => 'Europe/Paris',
  p_currency => 'EUR', p_country_code => 'FR', p_slug => 'paris-dst', p_with_presets => false,
  p_hours => (select jsonb_agg(jsonb_build_object('weekday', d, 'opens_at', '09:00', 'closes_at', '10:00'))
                from generate_series(0, 6) d));
select set_config('request.jwt.claims', '', true);

do $$
declare
  v_biz uuid := (select id from public.businesses where slug = 'paris-dst');
  v_service uuid;
begin
  update public.businesses set slot_interval_minutes = 60 where id = v_biz;
  insert into public.services (business_id, name, duration_minutes) values (v_biz, 'Hour', 60) returning id into v_service;
  insert into public.staff_services (business_id, staff_id, service_id)
    select v_biz, id, v_service from public.staff where business_id = v_biz;
  perform set_config('test.paris', v_biz::text, true);
  perform set_config('test.paris_service', v_service::text, true);
end;
$$;

-- Next last-Sunday-of-<month> at least two days away.
create function pg_temp.next_last_sunday(p_month int) returns date language sql as $$
  select min(d) from (
    select (make_date(y, p_month, 1) + interval '1 month' - interval '1 day')::date
           - extract(dow from make_date(y, p_month, 1) + interval '1 month' - interval '1 day')::int as d
      from generate_series(extract(year from now())::int, extract(year from now())::int + 1) y
  ) s where d > current_date + 1
$$;

create function pg_temp.paris_utc_hours(p_day date) returns table (day date, utc_hour int) language sql as $$
  select (s.start_at at time zone 'Europe/Paris')::date, extract(hour from s.start_at at time zone 'UTC')::int
    from private.compute_slots(current_setting('test.paris')::uuid, current_setting('test.paris_service')::uuid,
                               p_day - 1, p_day) s
   order by 1
$$;

select results_eq(
  $$ select utc_hour from pg_temp.paris_utc_hours(pg_temp.next_last_sunday(3)) $$,
  $$ values (8), (7) $$,
  'spring forward: 09:00 Paris is 08:00 UTC on Saturday and 07:00 UTC on the DST Sunday');
select results_eq(
  $$ select utc_hour from pg_temp.paris_utc_hours(pg_temp.next_last_sunday(10)) $$,
  $$ values (7), (8) $$,
  'fall back: 09:00 Paris is 07:00 UTC on Saturday and 08:00 UTC on the DST Sunday');
select results_eq(
  $$ select extract(hour from s.start_at at time zone 'UTC')::int
       from private.compute_slots(current_setting('test.biz')::uuid,
              (select id from public.services where business_id = current_setting('test.biz')::uuid and name = 'Quick'),
              current_setting('test.day')::date, current_setting('test.day')::date) s
      order by s.start_at limit 1 $$,
  $$ values (8) $$,
  'Algiers has no DST: 09:00 local is always 08:00 UTC');

select * from finish();
rollback;
