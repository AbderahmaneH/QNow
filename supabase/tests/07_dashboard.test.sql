-- Dashboard figures: no-show rate and revenue estimate.
begin;
create extension if not exists pgtap with schema extensions;
select plan(8);

insert into auth.users (id, email, aud, role, email_confirmed_at) values
  ('a1111111-1111-4111-8111-111111111111', 'owner@test.local', 'authenticated', 'authenticated', now()),
  ('b2222222-2222-4222-8222-222222222222', 'other@test.local', 'authenticated', 'authenticated', now());

select set_config('request.jwt.claims', '{"sub":"a1111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
select set_config('test.biz', (public.create_business(
  p_name => 'Dashboard Test', p_business_type => 'other', p_timezone => 'Africa/Algiers',
  p_currency => 'DZD', p_country_code => 'DZ', p_with_presets => false)).id::text, true);
select set_config('request.jwt.claims', '', true);

-- Past: 2 completed (1000 + 2000), 1 left confirmed (500, the business forgot to
-- mark it), 1 no-show (700), 1 cancelled (900). Upcoming: 2 confirmed (300 each).
do $$
declare
  v_biz uuid := current_setting('test.biz')::uuid;
  v_staff uuid := (select id from public.staff where business_id = v_biz);
  v_customer uuid;
  v_appt public.appointments;
  r record;
begin
  insert into public.customers (business_id, full_name, phone) values (v_biz, 'C', '+213550008888')
    returning id into v_customer;
  for r in
    select * from (values
      (1000, interval '-50 hours', 'completed'), (2000, interval '-49 hours', 'completed'),
      (500, interval '-48 hours', 'confirmed'), (700, interval '-47 hours', 'no_show'),
      (900, interval '-46 hours', 'cancelled'),
      (300, interval '30 hours', 'confirmed'), (300, interval '31 hours', 'confirmed')
    ) as t (price, offset_from_now, status)
  loop
    insert into public.services (business_id, name, duration_minutes, price_cents)
    values (v_biz, 'S' || r.price || r.offset_from_now, 30, r.price) returning id into v_appt.service_id;
    insert into public.staff_services (business_id, staff_id, service_id) values (v_biz, v_staff, v_appt.service_id);
    v_appt := private.create_appointment(v_biz, v_appt.service_id, v_customer,
                                         date_trunc('hour', now()) + r.offset_from_now, v_staff, 'app', false);
    update public.appointments set status = r.status::public.appointment_status where id = v_appt.id;
  end loop;
end;
$$;

select set_config('request.jwt.claims', '{"sub":"a1111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
set local role authenticated;
create temp table stats as select public.get_dashboard_stats(current_setting('test.biz')::uuid, 30) as s;

select is((select (s ->> 'period_happened')::int from stats), 3,
  'completed appointments plus past ones never marked count as happened');
select is((select (s ->> 'period_no_shows')::int from stats), 1, 'no-shows are counted');
select is((select (s ->> 'no_show_rate')::numeric from stats), 0.25,
  'no-show rate = no-shows / (happened + no-shows)');
select is((select (s ->> 'period_revenue_cents')::int from stats), 3500,
  'revenue estimate covers what happened, not cancellations or no-shows');
select is((select (s ->> 'upcoming_7d')::int from stats), 2, 'upcoming appointments for the next 7 days');
select is((select (s ->> 'upcoming_7d_revenue_cents')::int from stats), 600, 'expected revenue for the next 7 days');
select is((select (s ->> 'period_cancelled')::int from stats), 1, 'cancellations are counted separately');
reset role;

select set_config('request.jwt.claims', '{"sub":"b2222222-2222-4222-8222-222222222222","role":"authenticated"}', true);
set local role authenticated;
select throws_ok(format($$ select public.get_dashboard_stats(%L) $$, current_setting('test.biz')),
  'P0001', 'not_authorized', 'other users cannot read the dashboard');
reset role;

select * from finish();
rollback;
