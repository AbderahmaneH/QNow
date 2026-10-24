-- =============================================================================
-- Booking API.
--
--   Team app (authenticated members):
--     book_appointment, reschedule_appointment
--   Public booking page (service_role only, called by Edge Functions after
--   input validation and rate limiting):
--     public_get_business, public_get_slots, public_create_booking
--   Customer links from messages (service_role only):
--     manage_get_appointment, manage_get_slots, manage_confirm, manage_cancel,
--     manage_reschedule, issue_manage_token
-- =============================================================================

-- -----------------------------------------------------------------------------
-- Core booking. Snapshots the service, picks staff when none is given (least
-- busy first) and relies on the exclusion constraint for race safety: if a
-- concurrent booking wins, the next eligible staff member is tried.
-- -----------------------------------------------------------------------------
create function private.create_appointment(
  p_business_id           uuid,
  p_service_id            uuid,
  p_customer_id           uuid,
  p_start_at              timestamptz,
  p_staff_id              uuid,
  p_source                public.appointment_source,
  p_enforce_availability  boolean,
  p_customer_note         text default null,
  p_internal_note         text default null
)
returns public.appointments
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_business   public.businesses%rowtype;
  v_service    public.services%rowtype;
  v_staff_id   uuid;
  v_local_day  date;
  v_result     public.appointments%rowtype;
  v_public     boolean := p_source = 'public';
begin
  select * into v_business from public.businesses where id = p_business_id and deleted_at is null;
  if not found then
    perform private.fail('business_not_found');
  end if;

  select * into v_service
    from public.services
   where id = p_service_id and business_id = p_business_id and deleted_at is null and is_active
     and (not v_public or is_public);
  if not found then
    perform private.fail('service_not_found');
  end if;

  if not exists (select 1 from public.customers
                  where id = p_customer_id and business_id = p_business_id and deleted_at is null) then
    perform private.fail('customer_not_found');
  end if;

  if p_start_at is null then
    perform private.fail('invalid_start');
  end if;

  if p_staff_id is not null and not exists (
    select 1 from public.staff st
      join public.staff_services ss on ss.staff_id = st.id and ss.service_id = p_service_id
     where st.id = p_staff_id and st.business_id = p_business_id and st.deleted_at is null and st.is_active
       and (not v_public or st.is_bookable)
  ) then
    perform private.fail('staff_not_available', 'This person does not offer this service.');
  end if;

  v_local_day := (p_start_at at time zone v_business.timezone)::date;

  for v_staff_id in
    select st.id
      from public.staff st
      join public.staff_services ss on ss.staff_id = st.id and ss.service_id = p_service_id
     where st.business_id = p_business_id
       and st.deleted_at is null
       and st.is_active
       and (not v_public or st.is_bookable)
       and (p_staff_id is null or st.id = p_staff_id)
       and (not p_enforce_availability or exists (
             select 1
               from private.compute_slots(p_business_id, p_service_id, v_local_day, v_local_day, st.id, v_public) cs
              where cs.start_at = p_start_at))
     order by (select count(*) from public.appointments a
                where a.staff_id = st.id and a.status in ('pending', 'confirmed')
                  and a.start_at >= p_start_at - interval '12 hours'
                  and a.start_at < p_start_at + interval '12 hours'),
              st.sort_order, st.id
  loop
    begin
      insert into public.appointments (
        business_id, staff_id, service_id, customer_id, status, source, start_at, end_at,
        buffer_before_minutes, buffer_after_minutes, price_cents, currency, deposit_cents, deposit_status,
        customer_note, internal_note, created_by
      )
      values (
        p_business_id, v_staff_id, p_service_id, p_customer_id,
        case when not v_public or v_business.auto_confirm then 'confirmed' else 'pending' end::public.appointment_status,
        p_source, p_start_at, p_start_at + make_interval(mins => v_service.duration_minutes),
        v_service.buffer_before_minutes, v_service.buffer_after_minutes, v_service.price_cents,
        v_business.currency, v_service.deposit_cents,
        case when v_service.deposit_cents is null then 'none' else 'pending' end,
        p_customer_note, p_internal_note, (select auth.uid())
      )
      returning * into v_result;
      return v_result;
    exception
      when exclusion_violation then
        -- Another booking took this time for this person a moment ago.
        continue;
    end;
  end loop;

  perform private.fail('slot_unavailable', 'That time is no longer available.');
end;
$$;
revoke execute on function private.create_appointment(uuid, uuid, uuid, timestamptz, uuid,
  public.appointment_source, boolean, text, text) from public;

-- Move an appointment to a new start (and optionally another staff member).
-- Keeps its duration and price; the old reminders are replaced by trigger.
create function private.move_appointment(
  p_appointment_id        uuid,
  p_start_at              timestamptz,
  p_staff_id              uuid,
  p_enforce_availability  boolean,
  p_public                boolean
)
returns public.appointments
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_appt       public.appointments%rowtype;
  v_business   public.businesses%rowtype;
  v_staff_id   uuid;
  v_local_day  date;
  v_result     public.appointments%rowtype;
begin
  select * into v_appt from public.appointments where id = p_appointment_id for update;
  if not found then
    perform private.fail('appointment_not_found');
  end if;
  if v_appt.status not in ('pending', 'confirmed') then
    perform private.fail('appointment_not_active');
  end if;
  if p_start_at is null then
    perform private.fail('invalid_start');
  end if;

  select * into v_business from public.businesses where id = v_appt.business_id;
  v_local_day := (p_start_at at time zone v_business.timezone)::date;

  for v_staff_id in
    select st.id
      from public.staff st
     where st.business_id = v_appt.business_id
       and st.deleted_at is null
       and st.is_active
       and (p_staff_id is null or st.id = p_staff_id)
       and (st.id = v_appt.staff_id
            or (exists (select 1 from public.staff_services ss
                         where ss.staff_id = st.id and ss.service_id = v_appt.service_id)
                and (not p_public or st.is_bookable)))
       and (not p_enforce_availability or exists (
             select 1
               from private.compute_slots(v_appt.business_id, v_appt.service_id, v_local_day, v_local_day,
                                          st.id, p_public, v_appt.id) cs
              where cs.start_at = p_start_at))
     order by (st.id = v_appt.staff_id) desc, st.sort_order, st.id
  loop
    begin
      update public.appointments
         set start_at = p_start_at,
             end_at = p_start_at + (v_appt.end_at - v_appt.start_at),
             staff_id = v_staff_id
       where id = v_appt.id
      returning * into v_result;
      return v_result;
    exception
      when exclusion_violation then
        continue;
    end;
  end loop;

  perform private.fail('slot_unavailable', 'That time is no longer available.');
end;
$$;
revoke execute on function private.move_appointment(uuid, timestamptz, uuid, boolean, boolean) from public;

-- -----------------------------------------------------------------------------
-- Team app RPCs
-- -----------------------------------------------------------------------------
create function public.book_appointment(
  p_business_id           uuid,
  p_service_id            uuid,
  p_customer_id           uuid,
  p_start_at              timestamptz,
  p_staff_id              uuid default null,
  p_internal_note         text default null,
  p_enforce_availability  boolean default false
)
returns public.appointments
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not private.is_member(p_business_id) then
    perform private.fail('not_authorized');
  end if;
  -- Recording a walk-in shortly after the fact is fine; back-filling months is not.
  if p_start_at < now() - interval '7 days' then
    perform private.fail('invalid_start', 'Start time is too far in the past.');
  end if;
  return private.create_appointment(p_business_id, p_service_id, p_customer_id, p_start_at, p_staff_id,
                                    'app', p_enforce_availability, null, p_internal_note);
end;
$$;

create function public.reschedule_appointment(
  p_appointment_id        uuid,
  p_start_at              timestamptz,
  p_staff_id              uuid default null,
  p_enforce_availability  boolean default false
)
returns public.appointments
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_business_id uuid;
begin
  select business_id into v_business_id from public.appointments where id = p_appointment_id;
  if v_business_id is null or not private.is_member(v_business_id) then
    perform private.fail('appointment_not_found');
  end if;
  return private.move_appointment(p_appointment_id, p_start_at, p_staff_id, p_enforce_availability, false);
end;
$$;

revoke execute on function public.book_appointment(uuid, uuid, uuid, timestamptz, uuid, text, boolean)
  from public, anon;
revoke execute on function public.reschedule_appointment(uuid, timestamptz, uuid, boolean) from public, anon;
grant execute on function public.book_appointment(uuid, uuid, uuid, timestamptz, uuid, text, boolean)
  to authenticated;
grant execute on function public.reschedule_appointment(uuid, timestamptz, uuid, boolean) to authenticated;

-- -----------------------------------------------------------------------------
-- Customer link tokens
-- -----------------------------------------------------------------------------
create function private.issue_token(p_appointment_id uuid)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_token text;
  v_appt public.appointments%rowtype;
begin
  select * into v_appt from public.appointments where id = p_appointment_id;
  if not found then
    perform private.fail('appointment_not_found');
  end if;
  -- 256 random bits, URL-safe base64 without padding.
  v_token := translate(rtrim(encode(extensions.gen_random_bytes(32), 'base64'), '='), '+/', '-_');
  insert into public.appointment_tokens (business_id, appointment_id, token_hash, expires_at)
  values (v_appt.business_id, v_appt.id, extensions.digest(v_token, 'sha256'),
          greatest(v_appt.end_at, now()) + interval '30 days');
  return v_token;
end;
$$;
revoke execute on function private.issue_token(uuid) from public;

create function private.resolve_token(p_token text)
returns public.appointments
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_appt public.appointments%rowtype;
  v_hash bytea;
begin
  if p_token is null or char_length(p_token) not between 20 and 200 then
    perform private.fail('invalid_token');
  end if;
  v_hash := extensions.digest(p_token, 'sha256');

  select a.* into v_appt
    from public.appointment_tokens t
    join public.appointments a on a.id = t.appointment_id
   where t.token_hash = v_hash
     and t.expires_at > now();
  if not found then
    perform private.fail('invalid_token');
  end if;

  update public.appointment_tokens set last_used_at = now() where token_hash = v_hash;
  return v_appt;
end;
$$;
revoke execute on function private.resolve_token(text) from public;

create function public.issue_manage_token(p_appointment_id uuid)
returns text
language sql
security definer
set search_path = ''
as $$
  select private.issue_token(p_appointment_id);
$$;

-- -----------------------------------------------------------------------------
-- Public booking page
-- -----------------------------------------------------------------------------
create function private.public_business(p_slug text)
returns public.businesses
language sql
stable
security definer
set search_path = ''
as $$
  select * from public.businesses where slug = lower(p_slug) and deleted_at is null;
$$;
revoke execute on function private.public_business(text) from public;

create function private.accepting_bookings(p_business public.businesses)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select p_business.booking_enabled
     and coalesce((select l.can_operate from private.business_limits(p_business.id) l), false);
$$;
revoke execute on function private.accepting_bookings(public.businesses) from public;

-- Everything the booking page needs to render, or null if the slug is unknown.
create function public.public_get_business(p_slug text)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_business public.businesses%rowtype;
begin
  v_business := private.public_business(p_slug);
  if v_business.id is null then
    return null;
  end if;

  return jsonb_build_object(
    'business', jsonb_build_object(
      'id', v_business.id,
      'slug', v_business.slug,
      'name', v_business.name,
      'business_type', v_business.business_type,
      'description', v_business.description,
      'phone', v_business.phone,
      'email', v_business.email,
      'address_line', v_business.address_line,
      'city', v_business.city,
      'region', v_business.region,
      'country_code', v_business.country_code,
      'latitude', v_business.latitude,
      'longitude', v_business.longitude,
      'timezone', v_business.timezone,
      'currency', v_business.currency,
      'default_language', v_business.default_language,
      'min_notice_minutes', v_business.min_notice_minutes,
      'max_advance_days', v_business.max_advance_days,
      'cancellation_notice_minutes', v_business.cancellation_notice_minutes,
      'accepting_bookings', private.accepting_bookings(v_business)
    ),
    'services', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', s.id,
               'name', s.name,
               'description', s.description,
               'duration_minutes', s.duration_minutes,
               'price_cents', s.price_cents,
               'deposit_cents', s.deposit_cents,
               'staff_ids', (select jsonb_agg(ss.staff_id order by st.sort_order, st.display_name)
                               from public.staff_services ss
                               join public.staff st on st.id = ss.staff_id
                              where ss.service_id = s.id and st.deleted_at is null
                                and st.is_active and st.is_bookable)
             ) order by s.sort_order, s.name)
        from public.services s
       where s.business_id = v_business.id
         and s.deleted_at is null and s.is_active and s.is_public
         and exists (select 1 from public.staff_services ss
                       join public.staff st on st.id = ss.staff_id
                      where ss.service_id = s.id and st.deleted_at is null
                        and st.is_active and st.is_bookable)
    ), '[]'::jsonb),
    'staff', coalesce((
      select jsonb_agg(jsonb_build_object(
               'id', st.id, 'display_name', st.display_name, 'bio', st.bio, 'color', st.color
             ) order by st.sort_order, st.display_name)
        from public.staff st
       where st.business_id = v_business.id
         and st.deleted_at is null and st.is_active and st.is_bookable
    ), '[]'::jsonb),
    'hours', coalesce((
      select jsonb_agg(jsonb_build_object(
               'weekday', bh.weekday,
               'opens_at', to_char(bh.opens_at, 'HH24:MI'),
               'closes_at', to_char(bh.closes_at, 'HH24:MI')
             ) order by bh.weekday, bh.opens_at)
        from public.business_hours bh
       where bh.business_id = v_business.id
    ), '[]'::jsonb)
  );
end;
$$;

create function public.public_get_slots(
  p_slug        text,
  p_service_id  uuid,
  p_from        date,
  p_to          date,
  p_staff_id    uuid default null
)
returns table (staff_id uuid, start_at timestamptz, end_at timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_business public.businesses%rowtype;
begin
  v_business := private.public_business(p_slug);
  if v_business.id is null then
    perform private.fail('business_not_found');
  end if;
  if not private.accepting_bookings(v_business) then
    return;
  end if;
  return query
    select * from private.compute_slots(v_business.id, p_service_id, p_from, p_to, p_staff_id, true);
end;
$$;

-- Create a booking from the public page. Phone must already be normalized to
-- E.164 by the caller. Returns the appointment and a manage-link token.
create function public.public_create_booking(
  p_slug        text,
  p_service_id  uuid,
  p_start_at    timestamptz,
  p_full_name   text,
  p_phone       text,
  p_email       text,
  p_channel     public.reminder_channel,
  p_language    text default null,
  p_staff_id    uuid default null,
  p_note        text default null
)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_business     public.businesses%rowtype;
  v_customer_id  uuid;
  v_appt         public.appointments%rowtype;
  v_active       integer;
  v_email        text := lower(nullif(btrim(p_email), ''));
  v_phone        text := nullif(btrim(p_phone), '');
  v_language     text := case when p_language in ('en', 'fr', 'ar') then p_language end;
begin
  perform set_config('app.actor', 'customer', true);

  v_business := private.public_business(p_slug);
  if v_business.id is null then
    perform private.fail('business_not_found');
  end if;
  if not private.accepting_bookings(v_business) then
    perform private.fail('booking_disabled', 'This business is not taking online bookings right now.');
  end if;
  if v_phone is null and v_email is null then
    perform private.fail('contact_required', 'A phone number or email is required.');
  end if;
  if p_channel = 'push' then
    perform private.fail('invalid_channel');
  end if;
  if p_channel in ('sms', 'whatsapp') and v_phone is null then
    perform private.fail('phone_required');
  end if;
  if p_channel = 'email' and v_email is null then
    perform private.fail('email_required');
  end if;

  -- The same person booking again is recognised by phone, then by email.
  select id into v_customer_id
    from public.customers
   where business_id = v_business.id and deleted_at is null
     and ((v_phone is not null and phone = v_phone)
          or (v_phone is null and lower(email) = v_email))
   limit 1;

  if v_customer_id is null then
    insert into public.customers (business_id, full_name, phone, email, reminder_channel, language)
    values (v_business.id, btrim(p_full_name), v_phone, v_email, p_channel, v_language)
    returning id into v_customer_id;
  else
    -- Only fill gaps; never overwrite details the business has edited.
    update public.customers
       set email = coalesce(email, v_email),
           phone = coalesce(phone, v_phone),
           language = coalesce(v_language, language),
           reminder_channel = p_channel
     where id = v_customer_id;
  end if;

  select count(*) into v_active
    from public.appointments
   where customer_id = v_customer_id and status in ('pending', 'confirmed') and start_at > now();
  if v_active >= v_business.max_active_bookings_per_customer then
    perform private.fail('too_many_active_bookings',
                         'You already have upcoming bookings here. Manage them from your confirmation message.');
  end if;

  v_appt := private.create_appointment(v_business.id, p_service_id, v_customer_id, p_start_at, p_staff_id,
                                       'public', true, nullif(btrim(p_note), ''), null);

  return jsonb_build_object(
    'appointment', private.appointment_summary(v_appt.id),
    'manage_token', private.issue_token(v_appt.id)
  );
end;
$$;

-- -----------------------------------------------------------------------------
-- Customer links
-- -----------------------------------------------------------------------------
create function private.appointment_summary(p_appointment_id uuid)
returns jsonb
language sql
stable
security definer
set search_path = ''
as $$
  select jsonb_build_object(
    'id', a.id,
    'status', a.status,
    'start_at', a.start_at,
    'end_at', a.end_at,
    'price_cents', a.price_cents,
    'currency', a.currency,
    'deposit_cents', a.deposit_cents,
    'customer_confirmed_at', a.customer_confirmed_at,
    'service', jsonb_build_object('id', s.id, 'name', s.name, 'duration_minutes', s.duration_minutes),
    'staff', jsonb_build_object('id', st.id, 'display_name', st.display_name),
    'customer', jsonb_build_object('full_name', c.full_name,
                                   'language', coalesce(c.language, b.default_language)),
    'business', jsonb_build_object('name', b.name, 'slug', b.slug, 'timezone', b.timezone,
                                   'country_code', b.country_code,
                                   'phone', b.phone, 'address_line', b.address_line, 'city', b.city,
                                   'default_language', b.default_language,
                                   'cancellation_notice_minutes', b.cancellation_notice_minutes),
    'can_confirm', a.status in ('pending', 'confirmed') and a.customer_confirmed_at is null
                   and a.start_at > now(),
    'can_cancel', a.status in ('pending', 'confirmed')
                  and a.start_at - now() >= make_interval(mins => b.cancellation_notice_minutes),
    'can_reschedule', a.status in ('pending', 'confirmed')
                      and a.start_at - now() >= make_interval(mins => b.cancellation_notice_minutes)
                      and private.accepting_bookings(b)
  )
  from public.appointments a
  join public.services s on s.id = a.service_id
  join public.staff st on st.id = a.staff_id
  join public.customers c on c.id = a.customer_id
  join public.businesses b on b.id = a.business_id
  where a.id = p_appointment_id;
$$;
revoke execute on function private.appointment_summary(uuid) from public;

create function public.manage_get_appointment(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_appt public.appointments%rowtype;
begin
  v_appt := private.resolve_token(p_token);
  return private.appointment_summary(v_appt.id);
end;
$$;

create function public.manage_get_slots(p_token text, p_from date, p_to date)
returns table (staff_id uuid, start_at timestamptz, end_at timestamptz)
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_appt public.appointments%rowtype;
begin
  v_appt := private.resolve_token(p_token);
  return query
    select * from private.compute_slots(v_appt.business_id, v_appt.service_id, p_from, p_to, null, true,
                                        v_appt.id);
end;
$$;

create function public.manage_confirm(p_token text)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_appt public.appointments%rowtype;
begin
  perform set_config('app.actor', 'customer', true);
  v_appt := private.resolve_token(p_token);
  if v_appt.status not in ('pending', 'confirmed') or v_appt.start_at <= now() then
    perform private.fail('appointment_not_active');
  end if;
  update public.appointments
     set customer_confirmed_at = coalesce(customer_confirmed_at, now())
   where id = v_appt.id;
  return private.appointment_summary(v_appt.id);
end;
$$;

create function public.manage_cancel(p_token text, p_reason text default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_appt public.appointments%rowtype;
  v_notice integer;
begin
  perform set_config('app.actor', 'customer', true);
  v_appt := private.resolve_token(p_token);
  if v_appt.status not in ('pending', 'confirmed') then
    perform private.fail('appointment_not_active');
  end if;
  select cancellation_notice_minutes into v_notice from public.businesses where id = v_appt.business_id;
  if v_appt.start_at - now() < make_interval(mins => v_notice) then
    perform private.fail('cancellation_window_passed', 'It is too late to cancel online. Please call the business.');
  end if;
  update public.appointments
     set status = 'cancelled',
         cancelled_by = 'customer',
         cancellation_reason = left(nullif(btrim(p_reason), ''), 500)
   where id = v_appt.id;
  return private.appointment_summary(v_appt.id);
end;
$$;

create function public.manage_reschedule(p_token text, p_start_at timestamptz, p_staff_id uuid default null)
returns jsonb
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_appt public.appointments%rowtype;
  v_business public.businesses%rowtype;
begin
  perform set_config('app.actor', 'customer', true);
  v_appt := private.resolve_token(p_token);
  if v_appt.status not in ('pending', 'confirmed') then
    perform private.fail('appointment_not_active');
  end if;
  select * into v_business from public.businesses where id = v_appt.business_id;
  if v_appt.start_at - now() < make_interval(mins => v_business.cancellation_notice_minutes) then
    perform private.fail('cancellation_window_passed', 'It is too late to change this booking online.');
  end if;
  if not private.accepting_bookings(v_business) then
    perform private.fail('booking_disabled');
  end if;
  perform private.move_appointment(v_appt.id, p_start_at, p_staff_id, true, true);
  return private.appointment_summary(v_appt.id);
end;
$$;

-- -----------------------------------------------------------------------------
-- Rate limiting for public endpoints (fixed window, per key).
-- -----------------------------------------------------------------------------
create table private.rate_limits (
  key           text not null check (char_length(key) <= 200),
  window_start  timestamptz not null,
  hits          integer not null default 1,
  primary key (key, window_start)
);

-- Returns true if this hit is within the limit.
create function public.check_rate_limit(p_key text, p_max integer, p_window_seconds integer)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_window timestamptz;
  v_hits integer;
begin
  if p_window_seconds < 1 or p_max < 1 then
    perform private.fail('invalid_rate_limit');
  end if;
  v_window := to_timestamp(floor(extract(epoch from now()) / p_window_seconds) * p_window_seconds);
  insert into private.rate_limits as r (key, window_start)
  values (p_key, v_window)
  on conflict (key, window_start) do update set hits = r.hits + 1
  returning r.hits into v_hits;
  return v_hits <= p_max;
end;
$$;

-- -----------------------------------------------------------------------------
-- Grants: everything in this section is for the Edge Functions only.
-- -----------------------------------------------------------------------------
revoke execute on function public.issue_manage_token(uuid) from public, anon, authenticated;
revoke execute on function public.public_get_business(text) from public, anon, authenticated;
revoke execute on function public.public_get_slots(text, uuid, date, date, uuid) from public, anon, authenticated;
revoke execute on function public.public_create_booking(text, uuid, timestamptz, text, text, text,
  public.reminder_channel, text, uuid, text) from public, anon, authenticated;
revoke execute on function public.manage_get_appointment(text) from public, anon, authenticated;
revoke execute on function public.manage_get_slots(text, date, date) from public, anon, authenticated;
revoke execute on function public.manage_confirm(text) from public, anon, authenticated;
revoke execute on function public.manage_cancel(text, text) from public, anon, authenticated;
revoke execute on function public.manage_reschedule(text, timestamptz, uuid) from public, anon, authenticated;
revoke execute on function public.check_rate_limit(text, integer, integer) from public, anon, authenticated;

grant execute on function public.issue_manage_token(uuid) to service_role;
grant execute on function public.public_get_business(text) to service_role;
grant execute on function public.public_get_slots(text, uuid, date, date, uuid) to service_role;
grant execute on function public.public_create_booking(text, uuid, timestamptz, text, text, text,
  public.reminder_channel, text, uuid, text) to service_role;
grant execute on function public.manage_get_appointment(text) to service_role;
grant execute on function public.manage_get_slots(text, date, date) to service_role;
grant execute on function public.manage_confirm(text) to service_role;
grant execute on function public.manage_cancel(text, text) to service_role;
grant execute on function public.manage_reschedule(text, timestamptz, uuid) to service_role;
grant execute on function public.check_rate_limit(text, integer, integer) to service_role;
