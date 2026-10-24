-- =============================================================================
-- Onboarding: one call creates a ready-to-book business.
--
-- create_business() makes the business, the owner membership, a staff record
-- for the owner, opening hours, preset services for the business type (in the
-- chosen language) and a 14-day trial. The owner can edit everything after.
-- =============================================================================

create table private.service_presets (
  business_type         public.business_type not null,
  sort_order            integer not null,
  duration_minutes      integer not null,
  buffer_after_minutes  integer not null default 0,
  name_en               text not null,
  name_fr               text not null,
  name_ar               text not null,
  primary key (business_type, sort_order)
);

insert into private.service_presets
  (business_type, sort_order, duration_minutes, buffer_after_minutes, name_en, name_fr, name_ar)
values
  ('barber',   1,  30,  5, 'Haircut',            'Coupe',                'قص الشعر'),
  ('barber',   2,  15,  5, 'Beard trim',         'Taille de barbe',      'تهذيب اللحية'),
  ('barber',   3,  45,  5, 'Haircut and beard',  'Coupe et barbe',       'قص الشعر واللحية'),
  ('barber',   4,  20,  5, 'Kids haircut',       'Coupe enfant',         'قص شعر الأطفال'),
  ('salon',    1,  45, 10, 'Blow-dry',           'Brushing',             'تسريح الشعر'),
  ('salon',    2, 120, 15, 'Hair colouring',     'Coloration',           'صبغ الشعر'),
  ('salon',    3,  45, 10, 'Manicure',           'Manucure',             'مانيكير'),
  ('salon',    4,  60, 10, 'Facial',             'Soin du visage',       'عناية بالبشرة'),
  ('clinic',   1,  20,  5, 'Consultation',       'Consultation',         'استشارة'),
  ('clinic',   2,  15,  5, 'Follow-up visit',    'Visite de contrôle',   'زيارة متابعة'),
  ('clinic',   3,  30, 10, 'Check-up',           'Bilan de santé',       'فحص عام'),
  ('tutor',    1,  60,  0, 'Lesson (1 hour)',    'Cours (1 heure)',      'درس (ساعة)'),
  ('tutor',    2,  90,  0, 'Lesson (1.5 hours)', 'Cours (1 h 30)',       'درس (ساعة ونصف)'),
  ('tutor',    3,  30,  0, 'Trial lesson',       'Cours d''essai',       'درس تجريبي'),
  ('mechanic', 1,  45, 15, 'Oil change',         'Vidange',              'تغيير الزيت'),
  ('mechanic', 2,  60, 15, 'Diagnostic',         'Diagnostic',           'تشخيص الأعطال'),
  ('mechanic', 3,  30, 15, 'Tyre change',        'Changement de pneus',  'تغيير الإطارات'),
  ('mechanic', 4,  90, 15, 'Brake service',      'Entretien des freins', 'صيانة المكابح'),
  ('other',    1,  30,  0, 'Appointment',        'Rendez-vous',          'موعد'),
  ('other',    2,  60,  0, 'Long appointment',   'Rendez-vous long',     'موعد طويل');

-- ASCII slug from a name: accents folded, everything else becomes '-'.
create function private.slugify(p_text text)
returns text
language sql
immutable
set search_path = ''
as $$
  select left(trim(both '-' from regexp_replace(
           lower(translate(coalesce(p_text, ''),
                           'ÀÁÂÃÄÅàáâãäåÇçÈÉÊËèéêëÌÍÎÏìíîïÑñÒÓÔÕÖòóôõöÙÚÛÜùúûüÝýÿŒœÆæ',
                           'AAAAAAaaaaaaCcEEEEeeeeIIIIiiiiNnOOOOOoooooUUUUuuuuYyyOoAa')),
           '[^a-z0-9]+', '-', 'g')), 40);
$$;
revoke execute on function private.slugify(text) from public;

create function private.available_slug(p_base text)
returns text
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_base text := trim(both '-' from private.slugify(p_base));
  v_candidate text;
begin
  if char_length(v_base) < 3 then
    v_base := 'book';
  end if;
  v_candidate := v_base;
  for i in 1..20 loop
    if v_candidate ~ '^[a-z0-9][a-z0-9-]{1,46}[a-z0-9]$'
       and v_candidate not in ('api', 'admin', 'app', 'www', 'manage', 'help', 'login', 'signup',
                               'support', 'static', 'assets')
       and not exists (select 1 from public.businesses where slug = v_candidate) then
      return v_candidate;
    end if;
    v_candidate := v_base || '-' || substr(md5(random()::text || clock_timestamp()::text), 1, 4);
  end loop;
  perform private.fail('slug_unavailable');
end;
$$;
revoke execute on function private.available_slug(text) from public;

create function public.create_business(
  p_name                text,
  p_business_type       public.business_type,
  p_timezone            text,
  p_currency            text,
  p_country_code        text,
  p_language            text default 'en',
  p_phone               text default null,
  p_email               text default null,
  p_address_line        text default null,
  p_city                text default null,
  p_region              text default null,
  p_postal_code         text default null,
  p_latitude            double precision default null,
  p_longitude           double precision default null,
  p_slug                text default null,
  -- [{"weekday": 1, "opens_at": "09:00", "closes_at": "18:00"}, ...]; weekday 0 = Sunday
  p_hours               jsonb default null,
  p_owner_display_name  text default null,
  p_with_presets        boolean default true
)
returns public.businesses
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid       uuid := (select auth.uid());
  v_language  text := case when p_language in ('en', 'fr', 'ar') then p_language else 'en' end;
  v_slug      text;
  v_business  public.businesses%rowtype;
  v_staff_id  uuid;
  v_owner     text;
begin
  if v_uid is null then
    perform private.fail('not_authenticated');
  end if;
  if (select count(*) from public.memberships where user_id = v_uid and role = 'owner') >= 5 then
    perform private.fail('too_many_businesses');
  end if;

  if nullif(btrim(p_slug), '') is not null then
    v_slug := lower(btrim(p_slug));
    if exists (select 1 from public.businesses where slug = v_slug) then
      perform private.fail('slug_taken');
    end if;
  else
    v_slug := private.available_slug(p_name);
  end if;

  insert into public.businesses (
    slug, name, business_type, phone, email, address_line, city, region, postal_code, country_code,
    latitude, longitude, timezone, currency, default_language, created_by
  )
  values (
    v_slug, btrim(p_name), p_business_type, nullif(btrim(p_phone), ''), lower(nullif(btrim(p_email), '')),
    nullif(btrim(p_address_line), ''), nullif(btrim(p_city), ''), nullif(btrim(p_region), ''),
    nullif(btrim(p_postal_code), ''), upper(p_country_code), p_latitude, p_longitude, p_timezone,
    upper(p_currency), v_language, v_uid
  )
  returning * into v_business;

  insert into public.memberships (business_id, user_id, role) values (v_business.id, v_uid, 'owner');

  insert into public.subscriptions (business_id, plan_id, status, trial_ends_at)
  values (v_business.id, 'trial', 'trialing', now() + interval '14 days');

  select coalesce(nullif(btrim(p_owner_display_name), ''), nullif(p.full_name, ''),
                  split_part(u.email, '@', 1), 'Owner')
    into v_owner
    from auth.users u
    left join public.profiles p on p.id = u.id
   where u.id = v_uid;

  insert into public.staff (business_id, user_id, display_name)
  values (v_business.id, v_uid, left(coalesce(v_owner, 'Owner'), 80))
  returning id into v_staff_id;

  if p_hours is not null and jsonb_typeof(p_hours) = 'array' then
    insert into public.business_hours (business_id, weekday, opens_at, closes_at)
    select v_business.id, h.weekday, h.opens_at, h.closes_at
      from jsonb_to_recordset(p_hours) as h (weekday smallint, opens_at time, closes_at time);
  else
    -- Sensible default: Algeria's week runs Saturday-Thursday, most places Monday-Saturday.
    insert into public.business_hours (business_id, weekday, opens_at, closes_at)
    select v_business.id, d, time '09:00', time '18:00'
      from unnest(case when upper(p_country_code) = 'DZ' then array[6, 0, 1, 2, 3, 4]
                       else array[1, 2, 3, 4, 5, 6] end) as d;
  end if;

  if p_with_presets then
    with created as (
      insert into public.services (business_id, name, duration_minutes, buffer_after_minutes, sort_order)
      select v_business.id,
             case v_language when 'fr' then sp.name_fr when 'ar' then sp.name_ar else sp.name_en end,
             sp.duration_minutes, sp.buffer_after_minutes, sp.sort_order
        from private.service_presets sp
       where sp.business_type = p_business_type
      returning id
    )
    insert into public.staff_services (business_id, staff_id, service_id)
    select v_business.id, v_staff_id, created.id from created;
  end if;

  return v_business;
end;
$$;

-- Turns open invitations for the caller's confirmed email into memberships.
-- The app calls this right after every sign-in.
create function public.accept_pending_invitations()
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_uid    uuid := (select auth.uid());
  v_email  text;
  v_inv    public.invitations%rowtype;
  v_count  integer := 0;
begin
  if v_uid is null then
    return 0;
  end if;
  select lower(email) into v_email
    from auth.users
   where id = v_uid and email_confirmed_at is not null;
  if v_email is null then
    return 0;
  end if;

  for v_inv in
    select * from public.invitations
     where email = v_email and accepted_at is null and expires_at > now()
     for update
  loop
    insert into public.memberships (business_id, user_id, role)
    values (v_inv.business_id, v_uid, v_inv.role)
    on conflict (business_id, user_id) do nothing;

    if v_inv.staff_id is not null
       and not exists (select 1 from public.staff where business_id = v_inv.business_id and user_id = v_uid) then
      update public.staff set user_id = v_uid
       where id = v_inv.staff_id and business_id = v_inv.business_id and user_id is null;
    end if;

    update public.invitations set accepted_at = now(), accepted_by = v_uid where id = v_inv.id;
    v_count := v_count + 1;
  end loop;

  return v_count;
end;
$$;

revoke execute on function public.create_business(text, public.business_type, text, text, text, text, text,
  text, text, text, text, text, double precision, double precision, text, jsonb, text, boolean)
  from public, anon;
revoke execute on function public.accept_pending_invitations() from public, anon;
grant execute on function public.create_business(text, public.business_type, text, text, text, text, text,
  text, text, text, text, text, double precision, double precision, text, jsonb, text, boolean)
  to authenticated;
grant execute on function public.accept_pending_invitations() to authenticated;
