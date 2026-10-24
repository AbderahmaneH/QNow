-- =============================================================================
-- Local demo data. Runs on `supabase db reset` (local only; never on hosted
-- projects unless you run it yourself).
--
-- Every account's password is: password123
--
--   owner.barber@demo.test   Salon Karim (barber, Algiers)          + staff.barber@demo.test
--   owner.salon@demo.test    Beauty Lina (salon, Oran, Arabic)
--   owner.clinic@demo.test   Cabinet Mansouri (clinic, manual confirmation)
--   owner.tutor@demo.test    Sara Maths & Physics (tutor, English)
--   owner.garage@demo.test   Garage Atlas (mechanic, Blida)
--   owner.paris@demo.test    Barbier du Marais (barber, Paris: DST, EUR)
--   admin@demo.test          platform admin
--
-- Appointments are generated relative to now(), so the demo always has a
-- history and upcoming bookings.
-- =============================================================================

-- Example paid plans for local testing. Define your real ones in production.
insert into public.plans (id, name, price_cents, currency, max_staff, max_appointments_per_month,
                          max_messages_per_month, sort_order)
values
  ('solo', 'Solo', 150000, 'DZD', 1, 500, 500, 1),
  ('team', 'Team', 350000, 'DZD', 5, 2000, 2000, 2),
  ('pro', 'Pro', 700000, 'DZD', null, null, 5000, 3)
on conflict (id) do nothing;

-- -----------------------------------------------------------------------------
-- Auth users
-- -----------------------------------------------------------------------------
create schema seed_helpers;

create function seed_helpers.create_user(p_id uuid, p_email text, p_full_name text, p_language text)
returns void
language sql
as $$
  insert into auth.users (
    instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
    raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
    confirmation_token, recovery_token, email_change_token_new, email_change
  )
  values (
    '00000000-0000-0000-0000-000000000000', p_id, 'authenticated', 'authenticated', p_email,
    extensions.crypt('password123', extensions.gen_salt('bf')), now(),
    '{"provider": "email", "providers": ["email"]}',
    jsonb_build_object('full_name', p_full_name, 'language', p_language),
    now(), now(), '', '', '', ''
  );
  insert into auth.identities (provider_id, user_id, identity_data, provider, last_sign_in_at, created_at, updated_at)
  values (
    p_id::text, p_id,
    jsonb_build_object('sub', p_id::text, 'email', p_email, 'email_verified', true),
    'email', now(), now(), now()
  );
$$;

-- Act as a user for the calls that follow (what the app does after login).
create function seed_helpers.act_as(p_user uuid)
returns void
language sql
as $$
  select set_config('request.jwt.claims',
                    jsonb_build_object('sub', p_user, 'role', 'authenticated')::text, false);
$$;

-- Fill a business with customers' past and upcoming appointments at the given
-- local times on each open day. Past ones get realistic outcomes.
create function seed_helpers.generate_appointments(
  p_business_id uuid, p_days_back integer, p_days_ahead integer, p_times time[]
)
returns void
language plpgsql
as $$
declare
  v_tz text;
  v_day date;
  v_time time;
  v_staff uuid[];
  v_services uuid[];
  v_customers uuid[];
  v_appt public.appointments;
  v_n integer := 0;
  v_staff_idx integer;
  v_service uuid;
  v_length interval;
begin
  select timezone into v_tz from public.businesses where id = p_business_id;
  select array_agg(id order by sort_order, created_at) into v_staff
    from public.staff where business_id = p_business_id and deleted_at is null;
  select array_agg(id order by sort_order) into v_services
    from public.services where business_id = p_business_id and deleted_at is null;
  select array_agg(id order by created_at, full_name) into v_customers
    from public.customers where business_id = p_business_id;

  for v_day in
    select d::date from generate_series(
      (now() at time zone v_tz)::date - p_days_back,
      (now() at time zone v_tz)::date + p_days_ahead,
      interval '1 day') d
  loop
    if not exists (select 1 from public.business_hours
                    where business_id = p_business_id and weekday = extract(dow from v_day)) then
      continue;
    end if;
    foreach v_time in array p_times loop
      for v_staff_idx in 1 .. cardinality(v_staff) loop
        v_n := v_n + 1;
        -- Leave some gaps so the calendar does not look fully booked.
        continue when v_n % 3 = 0;
        v_service := v_services[1 + (v_n % cardinality(v_services))];
        select make_interval(mins => duration_minutes + buffer_after_minutes) into v_length
          from public.services where id = v_service;
        -- History is inserted without availability checks, so respect opening
        -- hours and personal hours here.
        continue when not exists (
          select 1 from public.business_hours bh
           where bh.business_id = p_business_id and bh.weekday = extract(dow from v_day)
             and bh.opens_at <= v_time and bh.closes_at >= v_time + v_length);
        continue when exists (select 1 from public.staff_hours where staff_id = v_staff[v_staff_idx])
                  and not exists (
          select 1 from public.staff_hours sh
           where sh.staff_id = v_staff[v_staff_idx] and sh.weekday = extract(dow from v_day)
             and sh.starts_at <= v_time and sh.ends_at >= v_time + v_length);
        begin
          v_appt := private.create_appointment(
            p_business_id,
            v_service,
            v_customers[1 + (v_n % cardinality(v_customers))],
            (v_day + v_time) at time zone v_tz,
            v_staff[v_staff_idx],
            'app',
            false
          );
        exception when others then
          -- Staff member not trained for that service, closed, etc.: skip.
          continue;
        end;
        if v_appt.end_at < now() then
          update public.appointments
             set status = case when v_n % 11 = 0 then 'no_show'
                               when v_n % 13 = 0 then 'cancelled'
                               else 'completed' end::public.appointment_status
           where id = v_appt.id;
        end if;
      end loop;
    end loop;
  end loop;
end;
$$;

select seed_helpers.create_user('a0000000-0000-4000-8000-000000000001', 'owner.barber@demo.test', 'Karim Haddad', 'fr');
select seed_helpers.create_user('a0000000-0000-4000-8000-000000000002', 'owner.salon@demo.test', 'Lina Benali', 'ar');
select seed_helpers.create_user('a0000000-0000-4000-8000-000000000003', 'owner.clinic@demo.test', 'Dr Yacine Mansouri', 'fr');
select seed_helpers.create_user('a0000000-0000-4000-8000-000000000004', 'owner.tutor@demo.test', 'Sara Amrani', 'en');
select seed_helpers.create_user('a0000000-0000-4000-8000-000000000005', 'owner.garage@demo.test', 'Omar Belkacem', 'fr');
select seed_helpers.create_user('a0000000-0000-4000-8000-000000000006', 'owner.paris@demo.test', 'Julien Martin', 'fr');
select seed_helpers.create_user('a0000000-0000-4000-8000-000000000007', 'staff.barber@demo.test', 'Amine Saidi', 'fr');
select seed_helpers.create_user('a0000000-0000-4000-8000-000000000009', 'admin@demo.test', 'Platform Admin', 'en');

insert into public.platform_admins (user_id) values ('a0000000-0000-4000-8000-000000000009');

-- -----------------------------------------------------------------------------
-- Businesses, created through the same RPC the app uses.
-- -----------------------------------------------------------------------------
select seed_helpers.act_as('a0000000-0000-4000-8000-000000000001');
select public.create_business(
  p_name => 'Salon Karim', p_business_type => 'barber', p_timezone => 'Africa/Algiers',
  p_currency => 'DZD', p_country_code => 'DZ', p_language => 'fr', p_phone => '+213550000001',
  p_address_line => '12 Rue Didouche Mourad', p_city => 'Alger', p_latitude => 36.7700, p_longitude => 3.0570,
  p_slug => 'salon-karim',
  p_hours => '[{"weekday":6,"opens_at":"09:00","closes_at":"19:00"},{"weekday":0,"opens_at":"09:00","closes_at":"19:00"},
               {"weekday":1,"opens_at":"09:00","closes_at":"19:00"},{"weekday":2,"opens_at":"09:00","closes_at":"19:00"},
               {"weekday":3,"opens_at":"09:00","closes_at":"19:00"},{"weekday":4,"opens_at":"09:00","closes_at":"13:00"}]');

select seed_helpers.act_as('a0000000-0000-4000-8000-000000000002');
select public.create_business(
  p_name => 'Beauty Lina', p_business_type => 'salon', p_timezone => 'Africa/Algiers',
  p_currency => 'DZD', p_country_code => 'DZ', p_language => 'ar', p_phone => '+213660000002',
  p_city => 'Oran', p_slug => 'beauty-lina');

select seed_helpers.act_as('a0000000-0000-4000-8000-000000000003');
select public.create_business(
  p_name => 'Cabinet Mansouri', p_business_type => 'clinic', p_timezone => 'Africa/Algiers',
  p_currency => 'DZD', p_country_code => 'DZ', p_language => 'fr', p_phone => '+213770000003',
  p_city => 'Constantine', p_slug => 'cabinet-mansouri');

select seed_helpers.act_as('a0000000-0000-4000-8000-000000000004');
select public.create_business(
  p_name => 'Sara Maths & Physics', p_business_type => 'tutor', p_timezone => 'Africa/Algiers',
  p_currency => 'DZD', p_country_code => 'DZ', p_language => 'en', p_email => 'owner.tutor@demo.test',
  p_city => 'Alger', p_slug => 'sara-tutoring',
  p_hours => '[{"weekday":6,"opens_at":"14:00","closes_at":"20:00"},{"weekday":0,"opens_at":"16:00","closes_at":"20:00"},
               {"weekday":2,"opens_at":"16:00","closes_at":"20:00"},{"weekday":4,"opens_at":"14:00","closes_at":"18:00"}]');

select seed_helpers.act_as('a0000000-0000-4000-8000-000000000005');
select public.create_business(
  p_name => 'Garage Atlas', p_business_type => 'mechanic', p_timezone => 'Africa/Algiers',
  p_currency => 'DZD', p_country_code => 'DZ', p_language => 'fr', p_phone => '+213550000005',
  p_city => 'Blida', p_slug => 'garage-atlas',
  p_hours => '[{"weekday":6,"opens_at":"08:00","closes_at":"12:00"},{"weekday":6,"opens_at":"13:30","closes_at":"17:30"},
               {"weekday":0,"opens_at":"08:00","closes_at":"12:00"},{"weekday":0,"opens_at":"13:30","closes_at":"17:30"},
               {"weekday":1,"opens_at":"08:00","closes_at":"12:00"},{"weekday":1,"opens_at":"13:30","closes_at":"17:30"},
               {"weekday":2,"opens_at":"08:00","closes_at":"12:00"},{"weekday":2,"opens_at":"13:30","closes_at":"17:30"},
               {"weekday":3,"opens_at":"08:00","closes_at":"12:00"},{"weekday":3,"opens_at":"13:30","closes_at":"17:30"}]');

select seed_helpers.act_as('a0000000-0000-4000-8000-000000000006');
select public.create_business(
  p_name => 'Barbier du Marais', p_business_type => 'barber', p_timezone => 'Europe/Paris',
  p_currency => 'EUR', p_country_code => 'FR', p_language => 'fr', p_phone => '+33600000006',
  p_address_line => '8 Rue des Rosiers', p_city => 'Paris', p_postal_code => '75004',
  p_latitude => 48.8570, p_longitude => 2.3590, p_slug => 'barbier-du-marais',
  p_hours => '[{"weekday":2,"opens_at":"10:00","closes_at":"19:00"},{"weekday":3,"opens_at":"10:00","closes_at":"19:00"},
               {"weekday":4,"opens_at":"10:00","closes_at":"19:00"},{"weekday":5,"opens_at":"10:00","closes_at":"20:00"},
               {"weekday":6,"opens_at":"09:00","closes_at":"18:00"}]');

-- Back to the seed's own identity.
select set_config('request.jwt.claims', '', false);

-- -----------------------------------------------------------------------------
-- Prices, team, schedules, customers
-- -----------------------------------------------------------------------------
do $$
declare
  v_barber uuid := (select id from public.businesses where slug = 'salon-karim');
  v_salon uuid := (select id from public.businesses where slug = 'beauty-lina');
  v_clinic uuid := (select id from public.businesses where slug = 'cabinet-mansouri');
  v_tutor uuid := (select id from public.businesses where slug = 'sara-tutoring');
  v_garage uuid := (select id from public.businesses where slug = 'garage-atlas');
  v_paris uuid := (select id from public.businesses where slug = 'barbier-du-marais');
  v_amine uuid;
  v_yanis uuid;
  v_wd smallint;
begin
  -- Paid plans for two of them; the rest stay on the trial.
  update public.subscriptions
     set plan_id = 'team', status = 'active', trial_ends_at = null,
         current_period_start = date_trunc('month', now()),
         current_period_end = date_trunc('month', now()) + interval '1 month',
         provider = 'manual'
   where business_id in (v_barber, v_paris);

  -- Prices in minor units (DZD and EUR both have 2 decimals).
  update public.services set price_cents = (array[80000, 40000, 110000, 60000])[sort_order]
   where business_id = v_barber;
  update public.services set price_cents = (array[150000, 600000, 200000, 300000])[sort_order]
   where business_id = v_salon;
  update public.services set price_cents = (array[200000, 100000, 350000])[sort_order],
                              deposit_cents = case when sort_order = 3 then 100000 end
   where business_id = v_clinic;
  update public.services set price_cents = (array[150000, 220000, 0])[sort_order]
   where business_id = v_tutor;
  update public.services set price_cents = (array[250000, 300000, 150000, 800000])[sort_order]
   where business_id = v_garage;
  update public.services set price_cents = (array[3500, 2000, 5000, 2500])[sort_order],
                              buffer_before_minutes = case when sort_order = 3 then 5 else 0 end
   where business_id = v_paris;

  -- Clinic confirms online requests by hand; tutor only takes bookings a day ahead.
  update public.businesses set auto_confirm = false where id = v_clinic;
  update public.businesses set min_notice_minutes = 1440, slot_interval_minutes = 30 where id = v_tutor;

  -- Salon Karim: two more barbers. Amine has a login, Yanis does not.
  insert into public.staff (business_id, user_id, display_name, phone, color, sort_order)
  values (v_barber, 'a0000000-0000-4000-8000-000000000007', 'Amine', '+213550000007', '#2E86AB', 1)
  returning id into v_amine;
  insert into public.staff (business_id, display_name, color, sort_order)
  values (v_barber, 'Yanis', '#A23B72', 2)
  returning id into v_yanis;
  insert into public.memberships (business_id, user_id, role)
  values (v_barber, 'a0000000-0000-4000-8000-000000000007', 'staff');

  insert into public.staff_services (business_id, staff_id, service_id)
  select v_barber, s.id, sv.id
    from (values (v_amine), (v_yanis)) as s (id)
    cross join public.services sv
   where sv.business_id = v_barber
     and not (s.id = v_yanis and sv.sort_order = 4);   -- Yanis does not do kids' cuts

  -- Yanis works afternoons Saturday to Wednesday.
  insert into public.staff_hours (business_id, staff_id, weekday, starts_at, ends_at)
  select v_barber, v_yanis, d, '13:00', '19:00' from unnest(array[6, 0, 1, 2, 3]) as d;

  -- Lunch break for everyone else at Salon Karim on full days.
  foreach v_wd in array array[6, 0, 1, 2, 3]::smallint[] loop
    insert into public.staff_breaks (business_id, staff_id, weekday, starts_at, ends_at, label)
    select v_barber, st.id, v_wd, '12:30', '13:30', 'Déjeuner'
      from public.staff st where st.business_id = v_barber and st.id <> v_yanis;
  end loop;

  -- Amine is off for two days next week; the salon closes for a holiday in three weeks.
  insert into public.staff_time_off (business_id, staff_id, starts_at, ends_at, reason)
  values (v_barber, v_amine,
          ((now() at time zone 'Africa/Algiers')::date + 8)::timestamp at time zone 'Africa/Algiers',
          ((now() at time zone 'Africa/Algiers')::date + 10)::timestamp at time zone 'Africa/Algiers',
          'Congé');
  insert into public.business_closures (business_id, starts_on, ends_on, reason)
  values (v_barber, (now() at time zone 'Africa/Algiers')::date + 21,
          (now() at time zone 'Africa/Algiers')::date + 21, 'Jour férié');

  -- Customers
  insert into public.customers (business_id, full_name, phone, email, reminder_channel, language) values
    (v_barber, 'Mehdi Ait Ali',    '+213550100001', null, 'whatsapp', 'fr'),
    (v_barber, 'Sofiane Kaci',     '+213550100002', null, 'sms', 'ar'),
    (v_barber, 'Riad Bensalem',    '+213550100003', 'riad@example.com', 'email', 'fr'),
    (v_barber, 'Nassim Ouali',     '+213550100004', null, 'sms', null),
    (v_barber, 'Walid Cherif',     '+213550100005', null, 'none', null),
    (v_barber, 'Adel Boudiaf',     '+213550100006', null, 'whatsapp', 'ar'),
    (v_salon,  'Amina Rahmani',    '+213660100001', null, 'whatsapp', 'ar'),
    (v_salon,  'Yasmine Ferhat',   '+213660100002', 'yasmine@example.com', 'email', 'fr'),
    (v_salon,  'Nour El Houda',    '+213660100003', null, 'sms', 'ar'),
    (v_clinic, 'Fatima Zohra Mebarki', '+213770100001', null, 'sms', 'fr'),
    (v_clinic, 'Ahmed Bouzid',     '+213770100002', null, 'sms', 'ar'),
    (v_clinic, 'Leila Hamdi',      '+213770100003', 'leila@example.com', 'email', 'fr'),
    (v_tutor,  'Ines Belaid',      '+213550200001', 'ines.parent@example.com', 'email', 'en'),
    (v_tutor,  'Rayan Taleb',      '+213550200002', null, 'whatsapp', 'fr'),
    (v_garage, 'Karim Ziani',      '+213550300001', null, 'sms', 'fr'),
    (v_garage, 'Samir Lounes',     '+213550300002', null, 'whatsapp', 'ar'),
    (v_garage, 'Hocine Merabet',   '+213550300003', null, 'sms', 'fr'),
    (v_paris,  'Thomas Leroy',     '+33600100001', 'thomas@example.com', 'email', 'fr'),
    (v_paris,  'Hugo Bernard',     '+33600100002', null, 'sms', 'fr'),
    (v_paris,  'Lucas Petit',      '+33600100003', null, 'whatsapp', 'en');

  -- Appointments: 3 weeks of history and a week ahead.
  perform seed_helpers.generate_appointments(v_barber, 21, 7, array['09:30', '11:00', '14:00', '16:30']::time[]);
  perform seed_helpers.generate_appointments(v_salon, 21, 7, array['10:00', '14:00', '16:00']::time[]);
  perform seed_helpers.generate_appointments(v_clinic, 21, 7, array['09:00', '10:00', '11:00', '15:00']::time[]);
  perform seed_helpers.generate_appointments(v_tutor, 21, 7, array['16:00', '18:00']::time[]);
  perform seed_helpers.generate_appointments(v_garage, 21, 7, array['08:30', '10:00', '14:00']::time[]);
  perform seed_helpers.generate_appointments(v_paris, 21, 7, array['10:30', '14:00', '17:00']::time[]);
end;
$$;

-- Two online requests at the clinic, waiting for the doctor to confirm.
do $$
declare
  v_clinic public.businesses := (select b from public.businesses b where slug = 'cabinet-mansouri');
  v_service uuid := (select id from public.services where business_id = v_clinic.id and sort_order = 1);
  v_slot timestamptz;
  v_day date := (now() at time zone v_clinic.timezone)::date;
begin
  select start_at into v_slot
    from public.public_get_slots('cabinet-mansouri', v_service, v_day + 1, v_day + 7)
   order by start_at limit 1;
  if v_slot is not null then
    perform public.public_create_booking('cabinet-mansouri', v_service, v_slot, 'Karima Saadi',
                                         '+213770100009', null, 'sms', 'fr', null, 'Première consultation');
  end if;
  select start_at into v_slot
    from public.public_get_slots('cabinet-mansouri', v_service, v_day + 2, v_day + 7)
   order by start_at offset 1 limit 1;
  if v_slot is not null then
    perform public.public_create_booking('cabinet-mansouri', v_service, v_slot, 'Mourad Djebbar',
                                         '+213770100010', null, 'whatsapp', 'ar');
  end if;
  perform set_config('app.actor', '', false);
end;
$$;

-- Messages for past appointments would never be sent; drop them so the local
-- dispatcher only has realistic work to do.
delete from public.reminders r
 using public.appointments a
 where a.id = r.appointment_id and a.start_at < now();

-- Local Vault secrets so pg_cron can reach `supabase functions serve`.
-- Must match CRON_SECRET in supabase/functions/.env.
do $$
begin
  if exists (select 1 from pg_namespace where nspname = 'vault') then
    perform vault.create_secret('http://host.docker.internal:54321', 'project_url');
    perform vault.create_secret('local-dev-cron-secret', 'cron_secret');
  end if;
end;
$$;

drop schema seed_helpers cascade;
