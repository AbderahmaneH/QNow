-- QNow database, generated from supabase/migrations by `npm run db:schema`.
-- Paste into Supabase > SQL Editor on a NEW project and run once.
-- Do not edit by hand: change the migrations and regenerate.

-- ===========================================================================
-- 20261208000100_schema.sql
-- ===========================================================================
-- QNow schema: profiles, businesses, queues, queue entries.
--
-- Accounts live in Supabase Auth (auth.users). Passwords are never stored in
-- public tables. Every table has row level security; clients read with RLS and
-- change queue state only through the RPCs in the next migration, so ticket
-- numbers, capacity and the "one active entry per person" rule cannot race.

create extension if not exists pgcrypto with schema extensions;

-- ---------------------------------------------------------------------------
-- Types
-- ---------------------------------------------------------------------------
create type public.user_role as enum ('customer', 'business');

create type public.entry_status as enum (
  'waiting',  -- in line
  'called',   -- the business called them to the counter
  'served',   -- done
  'left',     -- the customer left the queue
  'removed',  -- the business removed them (or closed the queue)
  'no_show'   -- called but never came
);

create type public.business_category as enum (
  'pharmacy', 'post_office', 'bank', 'clinic', 'barber', 'government',
  'telecom', 'restaurant', 'retail', 'other'
);

-- ---------------------------------------------------------------------------
-- Helpers
-- ---------------------------------------------------------------------------
create function public._touch_updated_at() returns trigger
language plpgsql set search_path = '' as $$
begin
  new.updated_at := now();
  return new;
end $$;

-- ---------------------------------------------------------------------------
-- Profiles: one per auth user, created by a trigger on auth.users
-- ---------------------------------------------------------------------------
create table public.profiles (
  id          uuid primary key references auth.users (id) on delete cascade,
  role        public.user_role not null default 'customer',
  full_name   text not null check (char_length(btrim(full_name)) between 2 and 80),
  phone       text check (phone is null or phone ~ '^\+?[0-9]{8,15}$'),
  locale      text not null default 'en' check (locale in ('en', 'fr', 'ar')),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
comment on table public.profiles is 'Public part of an account. role is fixed at sign-up.';

create trigger profiles_touch before update on public.profiles
  for each row execute function public._touch_updated_at();

-- ---------------------------------------------------------------------------
-- Businesses: one per business account
-- ---------------------------------------------------------------------------
create table public.businesses (
  id           uuid primary key default gen_random_uuid(),
  owner_id     uuid not null unique references public.profiles (id) on delete cascade,
  name         text not null check (char_length(btrim(name)) between 2 and 80),
  category     public.business_category not null default 'other',
  phone        text check (phone is null or phone ~ '^\+?[0-9]{8,15}$'),
  address      text check (char_length(address) <= 200),
  area         text check (char_length(area) <= 80),
  city         text check (char_length(city) <= 80),
  wilaya       text check (char_length(wilaya) <= 80),
  postal_code  text check (char_length(postal_code) <= 12),
  landmark     text check (char_length(landmark) <= 120),
  latitude     double precision check (latitude between -90 and 90),
  longitude    double precision check (longitude between -180 and 180),
  timezone     text not null default 'Africa/Algiers',
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  constraint businesses_coordinates_together check ((latitude is null) = (longitude is null))
);
comment on column public.businesses.timezone is 'Used to decide what "today" means for daily stats.';

create trigger businesses_touch before update on public.businesses
  for each row execute function public._touch_updated_at();

-- ---------------------------------------------------------------------------
-- Queues
-- ---------------------------------------------------------------------------
create table public.queues (
  id                     uuid primary key default gen_random_uuid(),
  business_id            uuid not null references public.businesses (id) on delete cascade,
  name                   text not null check (char_length(btrim(name)) between 2 and 60),
  description            text check (char_length(description) <= 200),
  max_size               integer not null default 50 check (max_size between 1 and 500),
  avg_service_minutes    integer not null default 5 check (avg_service_minutes between 1 and 240),
  is_active              boolean not null default true,
  -- Maintained by public._sync_queue(); clients can read but never write them.
  next_ticket            integer not null default 1,
  waiting_count          integer not null default 0,
  now_serving            integer,
  minutes_per_person     integer not null default 5,
  avg_wait_minutes       integer,
  served_today           integer not null default 0,
  last_activity_at       timestamptz not null default now(),
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now()
);
comment on column public.queues.avg_service_minutes is 'Owner''s estimate, used until there is enough history.';
comment on column public.queues.minutes_per_person is 'Measured service pace (falls back to avg_service_minutes).';
comment on column public.queues.avg_wait_minutes is 'Average real wait of people served today; null when nobody was served yet.';

create index queues_business_idx on public.queues (business_id);

create trigger queues_touch before update on public.queues
  for each row execute function public._touch_updated_at();

-- ---------------------------------------------------------------------------
-- Queue entries: one row per person per visit
-- ---------------------------------------------------------------------------
create table public.queue_entries (
  id                 uuid primary key default gen_random_uuid(),
  queue_id           uuid not null references public.queues (id) on delete cascade,
  user_id            uuid references public.profiles (id) on delete set null,
  is_walk_in         boolean not null default false,
  display_name       text not null check (char_length(btrim(display_name)) between 1 and 80),
  phone              text check (phone is null or phone ~ '^\+?[0-9]{8,15}$'),
  ticket             integer not null check (ticket > 0),
  status             public.entry_status not null default 'waiting',
  notify             boolean not null default true,
  ahead_at_join      integer not null default 0,
  almost_alerted_at  timestamptz,
  joined_at          timestamptz not null default now(),
  called_at          timestamptz,
  served_at          timestamptz,
  ended_at           timestamptz
);
comment on column public.queue_entries.ticket is 'Order in the line. Position = active entries with a lower ticket + 1.';
comment on column public.queue_entries.notify is 'Customer wants push alerts for this entry.';

-- One active entry per person per queue; tickets unique among active entries.
create unique index queue_entries_one_active_per_user
  on public.queue_entries (queue_id, user_id)
  where user_id is not null and status in ('waiting', 'called');
create unique index queue_entries_active_ticket
  on public.queue_entries (queue_id, ticket)
  where status in ('waiting', 'called');
create index queue_entries_queue_status_idx on public.queue_entries (queue_id, status, ticket);
create index queue_entries_user_status_idx on public.queue_entries (user_id, status);
create index queue_entries_served_idx on public.queue_entries (queue_id, served_at desc) where status = 'served';

-- ---------------------------------------------------------------------------
-- Ownership helpers (security definer so policies do not recurse through RLS)
-- ---------------------------------------------------------------------------
create function public.my_business_id() returns uuid
language sql stable security definer set search_path = '' as $$
  select b.id from public.businesses b where b.owner_id = auth.uid()
$$;

create function public.owns_queue(p_queue_id uuid) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (
    select 1 from public.queues q
    join public.businesses b on b.id = q.business_id
    where q.id = p_queue_id and b.owner_id = auth.uid()
  )
$$;

-- ---------------------------------------------------------------------------
-- New auth user -> profile (+ business for business accounts)
-- ---------------------------------------------------------------------------
create function public._clean_phone(p text) returns text
language sql immutable set search_path = '' as $$
  select case
    when p is null then null
    when regexp_replace(p, '[\s\-\.\(\)]', '', 'g') ~ '^\+?[0-9]{8,15}$'
      then regexp_replace(p, '[\s\-\.\(\)]', '', 'g')
    else null
  end
$$;

create function public._try_float(p text) returns double precision
language plpgsql immutable set search_path = '' as $$
begin
  return p::double precision;
exception when others then
  return null;
end $$;

create function public.handle_new_user() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  meta     jsonb := coalesce(new.raw_user_meta_data, '{}'::jsonb);
  v_role   public.user_role := case when meta ->> 'role' = 'business' then 'business' else 'customer' end;
  v_name   text := left(nullif(btrim(meta ->> 'full_name'), ''), 80);
  v_locale text := case when meta ->> 'locale' in ('en', 'fr', 'ar') then meta ->> 'locale' else 'en' end;
  v_lat    double precision := public._try_float(meta ->> 'latitude');
  v_lng    double precision := public._try_float(meta ->> 'longitude');
begin
  if v_name is null or char_length(v_name) < 2 then
    v_name := coalesce(nullif(left(split_part(coalesce(new.email, ''), '@', 1), 80), ''), 'QNow user');
    if char_length(v_name) < 2 then v_name := 'QNow user'; end if;
  end if;

  insert into public.profiles (id, role, full_name, phone, locale)
  values (new.id, v_role, v_name, public._clean_phone(meta ->> 'phone'), v_locale);

  if v_role = 'business' then
    -- A bad business payload must not block the sign-up: the app asks the
    -- owner to finish the business profile when this row is missing.
    begin
      insert into public.businesses (owner_id, name, category, phone, address, area, city,
                                     wilaya, postal_code, landmark, latitude, longitude)
      values (
        new.id,
        coalesce(left(nullif(btrim(meta ->> 'business_name'), ''), 80), v_name),
        case when meta ->> 'category' in (select unnest(enum_range(null::public.business_category))::text)
             then (meta ->> 'category')::public.business_category else 'other' end,
        public._clean_phone(coalesce(meta ->> 'business_phone', meta ->> 'phone')),
        left(nullif(btrim(meta ->> 'address'), ''), 200),
        left(nullif(btrim(meta ->> 'area'), ''), 80),
        left(nullif(btrim(meta ->> 'city'), ''), 80),
        left(nullif(btrim(meta ->> 'wilaya'), ''), 80),
        left(nullif(btrim(meta ->> 'postal_code'), ''), 12),
        left(nullif(btrim(meta ->> 'landmark'), ''), 120),
        case when v_lat between -90 and 90 and v_lng between -180 and 180 then v_lat end,
        case when v_lat between -90 and 90 and v_lng between -180 and 180 then v_lng end
      );
    exception when others then
      raise warning 'handle_new_user: business row skipped for %: %', new.id, sqlerrm;
    end;
  end if;
  return new;
end $$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();

-- ---------------------------------------------------------------------------
-- Row level security
-- ---------------------------------------------------------------------------
alter table public.profiles      enable row level security;
alter table public.businesses    enable row level security;
alter table public.queues        enable row level security;
alter table public.queue_entries enable row level security;

-- Profiles: you see and edit only yourself. role cannot be changed.
create policy profiles_select_own on public.profiles
  for select to authenticated using (id = auth.uid());
create policy profiles_update_own on public.profiles
  for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- Businesses: every signed-in user can browse; owners edit their own.
create policy businesses_select_all on public.businesses
  for select to authenticated using (true);
create policy businesses_insert_own on public.businesses
  for insert to authenticated
  with check (
    owner_id = auth.uid()
    and exists (select 1 from public.profiles p where p.id = auth.uid() and p.role = 'business')
  );
create policy businesses_update_own on public.businesses
  for update to authenticated using (owner_id = auth.uid()) with check (owner_id = auth.uid());

-- Queues: everyone signed in can browse; the owner manages.
create policy queues_select_all on public.queues
  for select to authenticated using (true);
create policy queues_insert_owner on public.queues
  for insert to authenticated with check (business_id = public.my_business_id());
create policy queues_update_owner on public.queues
  for update to authenticated
  using (business_id = public.my_business_id())
  with check (business_id = public.my_business_id());
create policy queues_delete_owner on public.queues
  for delete to authenticated using (business_id = public.my_business_id());

-- Entries: a customer sees their own; the owner sees their queues' entries.
-- No insert/update/delete policies: changes go through the RPCs.
create policy queue_entries_select on public.queue_entries
  for select to authenticated
  using (user_id = auth.uid() or public.owns_queue(queue_id));

-- ---------------------------------------------------------------------------
-- Privileges (Supabase grants everything by default; narrow it down)
-- ---------------------------------------------------------------------------
revoke all on public.profiles, public.businesses, public.queues, public.queue_entries from anon, authenticated;

grant select on public.profiles to authenticated;
grant update (full_name, phone, locale) on public.profiles to authenticated;

grant select on public.businesses to authenticated;
grant insert (owner_id, name, category, phone, address, area, city, wilaya, postal_code,
              landmark, latitude, longitude, timezone) on public.businesses to authenticated;
grant update (name, category, phone, address, area, city, wilaya, postal_code,
              landmark, latitude, longitude, timezone) on public.businesses to authenticated;

grant select on public.queues to authenticated;
grant insert (business_id, name, description, max_size, avg_service_minutes, is_active)
  on public.queues to authenticated;
grant update (name, description, max_size, avg_service_minutes, is_active)
  on public.queues to authenticated;
grant delete on public.queues to authenticated;

grant select on public.queue_entries to authenticated;

grant all on public.profiles, public.businesses, public.queues, public.queue_entries to service_role;

revoke execute on function public._touch_updated_at(), public._clean_phone(text),
  public._try_float(text), public.handle_new_user() from public, anon, authenticated;
revoke execute on function public.my_business_id(), public.owns_queue(uuid) from public, anon;
grant execute on function public.my_business_id(), public.owns_queue(uuid) to authenticated;

-- ===========================================================================
-- 20261208000200_notifications.sql
-- ===========================================================================
-- Notifications: an in-app inbox plus push delivery.
--
-- Flow: queue RPCs insert a row in public.notifications (text already in the
-- customer's language) -> the AFTER INSERT trigger asks the send-push Edge
-- Function (via pg_net) to deliver it with Firebase Cloud Messaging -> the
-- function records push_status. The app also listens to this table through
-- Realtime, so alerts still reach an open app when push is not configured.

-- pg_net ships with every Supabase project. The guard only lets this file run
-- on plain Postgres (the local PGlite tests), where push is simply skipped.
do $$
begin
  create extension if not exists pg_net with schema extensions;
exception when others then
  raise notice 'pg_net is not available (%): push dispatch will be skipped', sqlerrm;
end $$;

create table public.notifications (
  id           bigint generated always as identity primary key,
  user_id      uuid not null references public.profiles (id) on delete cascade,
  kind         text not null check (kind in ('almost_turn', 'your_turn', 'removed', 'no_show', 'queue_closed')),
  title        text not null,
  body         text not null,
  data         jsonb not null default '{}'::jsonb,
  read_at      timestamptz,
  push_status  text not null default 'pending' check (push_status in ('pending', 'sent', 'failed', 'skipped')),
  push_error   text,
  created_at   timestamptz not null default now()
);
create index notifications_user_idx on public.notifications (user_id, created_at desc);

create table public.device_tokens (
  token       text primary key check (char_length(token) between 20 and 4096),
  user_id     uuid not null references public.profiles (id) on delete cascade,
  platform    text not null default 'android' check (platform in ('android', 'ios', 'web')),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create index device_tokens_user_idx on public.device_tokens (user_id);

alter table public.notifications enable row level security;
alter table public.device_tokens enable row level security;

create policy notifications_select_own on public.notifications
  for select to authenticated using (user_id = auth.uid());
create policy notifications_update_own on public.notifications
  for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy notifications_delete_own on public.notifications
  for delete to authenticated using (user_id = auth.uid());

create policy device_tokens_select_own on public.device_tokens
  for select to authenticated using (user_id = auth.uid());

revoke all on public.notifications, public.device_tokens from anon, authenticated;
grant select, delete on public.notifications to authenticated;
grant update (read_at) on public.notifications to authenticated;
grant select on public.device_tokens to authenticated;
grant all on public.notifications, public.device_tokens to service_role;

-- ---------------------------------------------------------------------------
-- Device tokens: a token belongs to whoever signed in on that device last.
-- ---------------------------------------------------------------------------
create function public.register_device_token(p_token text, p_platform text default 'android')
returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  insert into public.device_tokens (token, user_id, platform)
  values (p_token, auth.uid(), case when p_platform in ('android', 'ios', 'web') then p_platform else 'android' end)
  on conflict (token) do update
    set user_id = excluded.user_id, platform = excluded.platform, updated_at = now();
end $$;

create function public.unregister_device_token(p_token text)
returns void language sql security definer set search_path = '' as $$
  delete from public.device_tokens where token = p_token and user_id = auth.uid();
$$;

-- ---------------------------------------------------------------------------
-- Text in the customer's language
-- ---------------------------------------------------------------------------
create function public._notification_text(
  p_kind text, p_locale text, p_business text, p_queue text, p_ahead integer default 0,
  out title text, out body text
) language plpgsql immutable set search_path = '' as $$
declare
  b text := coalesce(p_business, '');
  q text := coalesce(p_queue, '');
  n integer := greatest(coalesce(p_ahead, 0), 0);
begin
  if p_locale = 'fr' then
    case p_kind
      when 'almost_turn' then
        title := 'C''est bientôt votre tour';
        body := case when n = 0 then format('Vous êtes le prochain chez %s · %s. Mettez-vous en route.', b, q)
                     when n = 1 then format('1 personne devant vous chez %s · %s. Mettez-vous en route.', b, q)
                     else format('%s personnes devant vous chez %s · %s. Mettez-vous en route.', n, b, q) end;
      when 'your_turn' then
        title := 'C''est votre tour !';
        body := format('%s vous attend · %s.', b, q);
      when 'removed' then
        title := 'Retiré de la file';
        body := format('%s vous a retiré de la file %s.', b, q);
      when 'no_show' then
        title := 'Tour manqué';
        body := format('%s a marqué votre tour comme manqué (%s).', b, q);
      else
        title := 'File fermée';
        body := format('%s a fermé la file %s. Votre place a été libérée.', b, q);
    end case;
  elsif p_locale = 'ar' then
    case p_kind
      when 'almost_turn' then
        title := 'اقترب دورك';
        body := case when n = 0 then format('أنت التالي في %s · %s. ابدأ بالتوجه إلى هناك.', b, q)
                     when n = 1 then format('أمامك شخص واحد في %s · %s. ابدأ بالتوجه إلى هناك.', b, q)
                     else format('أمامك %s أشخاص في %s · %s. ابدأ بالتوجه إلى هناك.', n, b, q) end;
      when 'your_turn' then
        title := 'حان دورك!';
        body := format('%s بانتظارك · %s.', b, q);
      when 'removed' then
        title := 'تمت إزالتك من الطابور';
        body := format('قام %s بإزالتك من طابور %s.', b, q);
      when 'no_show' then
        title := 'فاتك دورك';
        body := format('سجّل %s أنك فوّت دورك في %s.', b, q);
      else
        title := 'تم إغلاق الطابور';
        body := format('أغلق %s طابور %s. تم تحرير مكانك.', b, q);
    end case;
  else
    case p_kind
      when 'almost_turn' then
        title := 'Almost your turn';
        body := case when n = 0 then format('You''re next at %s · %s. Start heading over.', b, q)
                     when n = 1 then format('1 person ahead of you at %s · %s. Start heading over.', b, q)
                     else format('%s people ahead of you at %s · %s. Start heading over.', n, b, q) end;
      when 'your_turn' then
        title := 'It''s your turn!';
        body := format('%s is ready for you · %s.', b, q);
      when 'removed' then
        title := 'Removed from the queue';
        body := format('%s removed you from %s.', b, q);
      when 'no_show' then
        title := 'Turn missed';
        body := format('%s marked your turn at %s as missed.', b, q);
      else
        title := 'Queue closed';
        body := format('%s closed %s. Your place was released.', b, q);
    end case;
  end if;
end $$;

-- Insert a notification for the person behind an entry (no-op for walk-ins).
-- p_push = false keeps it in the inbox only.
create function public._notify_entry(p_entry_id uuid, p_kind text, p_ahead integer default 0, p_push boolean default true)
returns void language plpgsql security definer set search_path = '' as $$
declare
  r record;
  t record;
begin
  select e.id, e.user_id, e.queue_id, e.ticket, q.name as queue_name, b.name as business_name,
         b.id as business_id, p.locale
    into r
    from public.queue_entries e
    join public.queues q on q.id = e.queue_id
    join public.businesses b on b.id = q.business_id
    join public.profiles p on p.id = e.user_id
   where e.id = p_entry_id;
  if not found then return; end if;

  select * into t from public._notification_text(p_kind, r.locale, r.business_name, r.queue_name, p_ahead);

  insert into public.notifications (user_id, kind, title, body, data, push_status)
  values (r.user_id, p_kind, t.title, t.body,
          jsonb_build_object('entry_id', r.id, 'queue_id', r.queue_id, 'business_id', r.business_id,
                             'queue_name', r.queue_name, 'business_name', r.business_name, 'ahead', p_ahead),
          case when p_push then 'pending' else 'skipped' end);
end $$;

-- ---------------------------------------------------------------------------
-- Push dispatch: hand the new row to the send-push Edge Function.
-- Needs two Vault secrets (see docs/SUPABASE_SETUP.md):
--   qnow_functions_url  https://<project-ref>.supabase.co/functions/v1
--   qnow_push_secret    same value as the PUSH_WEBHOOK_SECRET function secret
-- Without them the row is marked skipped and the app's Realtime listener is
-- the only delivery path. A failure here never rolls back the queue action.
-- ---------------------------------------------------------------------------
create function public._dispatch_push() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_url    text;
  v_secret text;
begin
  if new.push_status <> 'pending' then
    return new;
  end if;

  if not exists (select 1 from public.device_tokens d where d.user_id = new.user_id) then
    update public.notifications set push_status = 'skipped', push_error = 'no registered device'
     where id = new.id;
    return new;
  end if;

  begin
    execute $q$select decrypted_secret from vault.decrypted_secrets where name = 'qnow_functions_url'$q$ into v_url;
    execute $q$select decrypted_secret from vault.decrypted_secrets where name = 'qnow_push_secret'$q$ into v_secret;
  exception when others then
    v_url := null;
  end;

  if v_url is null or v_secret is null then
    update public.notifications set push_status = 'skipped', push_error = 'push not configured'
     where id = new.id;
    return new;
  end if;

  execute 'select net.http_post(url := $1, body := $2, headers := $3, timeout_milliseconds := 8000)'
    using rtrim(v_url, '/') || '/send-push',
          jsonb_build_object('notification_id', new.id),
          jsonb_build_object('Content-Type', 'application/json', 'x-qnow-secret', v_secret);
  return new;
exception when others then
  update public.notifications set push_status = 'failed', push_error = left(sqlerrm, 300)
   where id = new.id;
  return new;
end $$;

create trigger notifications_dispatch_push
  after insert on public.notifications
  for each row execute function public._dispatch_push();

revoke execute on function public._notification_text(text, text, text, text, integer),
  public._notify_entry(uuid, text, integer, boolean), public._dispatch_push()
  from public, anon, authenticated;
revoke execute on function public.register_device_token(text, text),
  public.unregister_device_token(text) from public, anon;
grant execute on function public.register_device_token(text, text),
  public.unregister_device_token(text) to authenticated;

-- ===========================================================================
-- 20261208000300_queue_logic.sql
-- ===========================================================================
-- Queue logic. Every state change goes through one of these functions:
--   customers: join_queue, leave_queue, set_entry_notify, my_entries, browse_queues
--   businesses: add_walk_in, call_entry, call_next, serve_entry, remove_entry, close_queue
--   everyone:   delete_my_account
-- Each change locks the queue row first, so two phones pressing "join" or a
-- double tap on "serve" cannot hand out the same ticket or overfill a queue.
-- Errors are raised as short codes (queue_full, already_in_queue, ...) that the
-- app translates.

-- How many people ahead triggers the "almost your turn" alert.
create function public._almost_threshold() returns integer
language sql immutable set search_path = '' as $$ select 2 $$;

-- ---------------------------------------------------------------------------
-- Recompute a queue's derived numbers and send due "almost your turn" alerts.
-- ---------------------------------------------------------------------------
create function public._sync_queue(p_queue_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_tz           text;
  v_default      integer;
  v_day_start    timestamptz;
  v_pace         numeric;
  v_avg_wait     numeric;
  v_served_today integer;
  v_waiting      integer;
  v_now_serving  integer;
  r              record;
begin
  select b.timezone, q.avg_service_minutes into v_tz, v_default
    from public.queues q join public.businesses b on b.id = q.business_id
   where q.id = p_queue_id;
  if not found then return; end if;

  begin
    v_day_start := date_trunc('day', now() at time zone v_tz) at time zone v_tz;
  exception when others then
    v_day_start := date_trunc('day', now());
  end;

  -- Pace: average gap between the last (up to 10) serves of the past 3 hours.
  select extract(epoch from (max(s.served_at) - min(s.served_at))) / 60.0 / nullif(count(*) - 1, 0)
    into v_pace
    from (select e.served_at from public.queue_entries e
           where e.queue_id = p_queue_id and e.status = 'served'
             and e.served_at > now() - interval '3 hours'
           order by e.served_at desc limit 10) s;

  -- Real average wait (joined -> called) of the people served today.
  select avg(extract(epoch from (coalesce(e.called_at, e.served_at) - e.joined_at)) / 60.0),
         count(*)
    into v_avg_wait, v_served_today
    from public.queue_entries e
   where e.queue_id = p_queue_id and e.status = 'served' and e.served_at >= v_day_start;

  select count(*) into v_waiting
    from public.queue_entries e
   where e.queue_id = p_queue_id and e.status in ('waiting', 'called');

  select e.ticket into v_now_serving
    from public.queue_entries e
   where e.queue_id = p_queue_id and e.status = 'called'
   order by e.called_at desc nulls last limit 1;

  update public.queues set
    waiting_count      = v_waiting,
    now_serving        = v_now_serving,
    minutes_per_person = greatest(1, least(240, coalesce(round(v_pace)::integer, v_default))),
    avg_wait_minutes   = case when v_avg_wait is null then null else greatest(0, round(v_avg_wait)::integer) end,
    served_today       = coalesce(v_served_today, 0),
    last_activity_at   = now()
  where id = p_queue_id;

  -- "Almost your turn": once per entry, only after the line actually moved.
  for r in
    select x.id, x.ahead from (
      select e.id, e.status, e.user_id, e.notify, e.almost_alerted_at, e.ahead_at_join,
             (row_number() over (order by e.ticket) - 1)::integer as ahead
        from public.queue_entries e
       where e.queue_id = p_queue_id and e.status in ('waiting', 'called')
    ) x
    where x.status = 'waiting' and x.user_id is not null and x.notify
      and x.almost_alerted_at is null
      and x.ahead <= public._almost_threshold() and x.ahead < x.ahead_at_join
  loop
    update public.queue_entries set almost_alerted_at = now() where id = r.id;
    perform public._notify_entry(r.id, 'almost_turn', r.ahead, true);
  end loop;
end $$;

-- Lock the queue of an entry the caller's business owns; return the entry.
create function public._lock_owned_entry(p_entry_id uuid) returns public.queue_entries
language plpgsql security definer set search_path = '' as $$
declare
  v_entry public.queue_entries;
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  select * into v_entry from public.queue_entries where id = p_entry_id;
  if not found or not public.owns_queue(v_entry.queue_id) then
    raise exception 'entry_not_found';
  end if;
  perform 1 from public.queues where id = v_entry.queue_id for update;
  select * into v_entry from public.queue_entries where id = p_entry_id;
  return v_entry;
end $$;

-- ---------------------------------------------------------------------------
-- Customer actions
-- ---------------------------------------------------------------------------
create function public.join_queue(p_queue_id uuid) returns public.queue_entries
language plpgsql security definer set search_path = '' as $$
declare
  v_uid     uuid := auth.uid();
  v_profile public.profiles;
  v_queue   public.queues;
  v_active  integer;
  v_mine    integer;
  v_entry   public.queue_entries;
begin
  if v_uid is null then raise exception 'not_authenticated'; end if;

  -- Lock the profile too: serialises one person joining two queues at once.
  select * into v_profile from public.profiles where id = v_uid for update;
  if not found then raise exception 'profile_missing'; end if;
  if v_profile.role <> 'customer' then raise exception 'customers_only'; end if;

  select * into v_queue from public.queues where id = p_queue_id for update;
  if not found then raise exception 'queue_not_found'; end if;
  if not v_queue.is_active then raise exception 'queue_paused'; end if;

  if exists (select 1 from public.queue_entries
              where queue_id = p_queue_id and user_id = v_uid and status in ('waiting', 'called')) then
    raise exception 'already_in_queue';
  end if;

  select count(*) into v_mine from public.queue_entries
   where user_id = v_uid and status in ('waiting', 'called');
  if v_mine >= 3 then raise exception 'max_active_queues'; end if;

  select count(*) into v_active from public.queue_entries
   where queue_id = p_queue_id and status in ('waiting', 'called');
  if v_active >= v_queue.max_size then raise exception 'queue_full'; end if;

  insert into public.queue_entries (queue_id, user_id, display_name, phone, ticket, ahead_at_join)
  values (p_queue_id, v_uid, v_profile.full_name, v_profile.phone, v_queue.next_ticket, v_active)
  returning * into v_entry;

  update public.queues set next_ticket = next_ticket + 1 where id = p_queue_id;
  perform public._sync_queue(p_queue_id);
  return v_entry;
end $$;

create function public.leave_queue(p_entry_id uuid) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_queue_id uuid;
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  select queue_id into v_queue_id from public.queue_entries
   where id = p_entry_id and user_id = auth.uid();
  if not found then raise exception 'entry_not_found'; end if;

  perform 1 from public.queues where id = v_queue_id for update;
  update public.queue_entries set status = 'left', ended_at = now()
   where id = p_entry_id and status in ('waiting', 'called');
  if not found then raise exception 'entry_not_active'; end if;

  perform public._sync_queue(v_queue_id);
end $$;

create function public.set_entry_notify(p_entry_id uuid, p_notify boolean) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_queue_id uuid;
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  select queue_id into v_queue_id from public.queue_entries
   where id = p_entry_id and user_id = auth.uid() and status in ('waiting', 'called');
  if not found then raise exception 'entry_not_found'; end if;

  perform 1 from public.queues where id = v_queue_id for update;
  update public.queue_entries set notify = coalesce(p_notify, true) where id = p_entry_id;
  perform public._sync_queue(v_queue_id);
end $$;

-- The signed-in customer's active entries with live position and estimate.
create function public.my_entries()
returns table (
  entry_id           uuid,
  queue_id           uuid,
  status             public.entry_status,
  ticket             integer,
  "position"         integer,
  people_ahead       integer,
  ahead_at_join      integer,
  est_wait_minutes   integer,
  notify             boolean,
  joined_at          timestamptz,
  called_at          timestamptz,
  queue_name         text,
  queue_description  text,
  queue_active       boolean,
  waiting_count      integer,
  minutes_per_person integer,
  business_id        uuid,
  business_name      text,
  category           public.business_category,
  address            text,
  area               text,
  city               text,
  latitude           double precision,
  longitude          double precision
)
language sql stable security definer set search_path = '' as $$
  select e.id, e.queue_id, e.status, e.ticket,
         a.ahead + 1, a.ahead, e.ahead_at_join,
         a.ahead * q.minutes_per_person,
         e.notify, e.joined_at, e.called_at,
         q.name, q.description, q.is_active, q.waiting_count, q.minutes_per_person,
         b.id, b.name, b.category, b.address, b.area, b.city, b.latitude, b.longitude
    from public.queue_entries e
    join public.queues q on q.id = e.queue_id
    join public.businesses b on b.id = q.business_id
    cross join lateral (
      select count(*)::integer as ahead from public.queue_entries o
       where o.queue_id = e.queue_id and o.status in ('waiting', 'called') and o.ticket < e.ticket
    ) a
   where e.user_id = auth.uid() and e.status in ('waiting', 'called')
   order by e.joined_at
$$;

-- Active queues, nearest first when a location is given.
create function public.browse_queues(
  p_lat double precision default null,
  p_lng double precision default null,
  p_radius_km double precision default 50,
  p_search text default null,
  p_limit integer default 100
)
returns table (
  queue_id           uuid,
  queue_name         text,
  queue_description  text,
  max_size           integer,
  waiting_count      integer,
  minutes_per_person integer,
  now_serving        integer,
  business_id        uuid,
  business_name      text,
  category           public.business_category,
  address            text,
  area               text,
  city               text,
  phone              text,
  latitude           double precision,
  longitude          double precision,
  distance_km        double precision
)
language sql stable security invoker set search_path = '' as $$
  select * from (
    select q.id as queue_id, q.name as queue_name, q.description as queue_description,
           q.max_size, q.waiting_count, q.minutes_per_person, q.now_serving,
           b.id as business_id, b.name as business_name, b.category, b.address, b.area, b.city,
           b.phone, b.latitude, b.longitude,
           case when p_lat is null or p_lng is null or b.latitude is null then null
                else 2 * 6371 * asin(sqrt(
                       power(sin(radians(b.latitude - p_lat) / 2), 2)
                       + cos(radians(p_lat)) * cos(radians(b.latitude))
                         * power(sin(radians(b.longitude - p_lng) / 2), 2)))
           end as distance_km
      from public.queues q
      join public.businesses b on b.id = q.business_id
     where q.is_active
       and (coalesce(btrim(p_search), '') = ''
            or q.name ilike '%' || btrim(p_search) || '%'
            or b.name ilike '%' || btrim(p_search) || '%'
            or b.city ilike '%' || btrim(p_search) || '%'
            or b.area ilike '%' || btrim(p_search) || '%')
  ) s
  where p_lat is null or p_lng is null or s.distance_km is null
     or s.distance_km <= greatest(coalesce(p_radius_km, 50), 0.1)
  order by s.distance_km asc nulls last, s.waiting_count asc, s.queue_name asc
  limit least(greatest(coalesce(p_limit, 100), 1), 300)
$$;

-- ---------------------------------------------------------------------------
-- Business actions
-- ---------------------------------------------------------------------------
create function public.add_walk_in(p_queue_id uuid, p_name text, p_phone text default null)
returns public.queue_entries
language plpgsql security definer set search_path = '' as $$
declare
  v_queue  public.queues;
  v_active integer;
  v_entry  public.queue_entries;
  v_name   text := left(btrim(coalesce(p_name, '')), 80);
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  if not public.owns_queue(p_queue_id) then raise exception 'queue_not_found'; end if;
  if v_name = '' then raise exception 'name_required'; end if;
  if nullif(btrim(coalesce(p_phone, '')), '') is not null and public._clean_phone(p_phone) is null then
    raise exception 'invalid_phone';
  end if;

  select * into v_queue from public.queues where id = p_queue_id for update;
  select count(*) into v_active from public.queue_entries
   where queue_id = p_queue_id and status in ('waiting', 'called');
  if v_active >= v_queue.max_size then raise exception 'queue_full'; end if;

  insert into public.queue_entries (queue_id, user_id, is_walk_in, display_name, phone, ticket, notify, ahead_at_join)
  values (p_queue_id, null, true, v_name, public._clean_phone(p_phone), v_queue.next_ticket, false, v_active)
  returning * into v_entry;

  update public.queues set next_ticket = next_ticket + 1 where id = p_queue_id;
  perform public._sync_queue(p_queue_id);
  return v_entry;
end $$;

-- Call someone to the counter (calling an already-called entry re-sends the alert).
create function public.call_entry(p_entry_id uuid) returns public.queue_entries
language plpgsql security definer set search_path = '' as $$
declare
  v_entry public.queue_entries := public._lock_owned_entry(p_entry_id);
begin
  if v_entry.status not in ('waiting', 'called') then raise exception 'entry_not_active'; end if;

  update public.queue_entries
     set status = 'called', called_at = coalesce(called_at, now())
   where id = p_entry_id
  returning * into v_entry;

  perform public._notify_entry(p_entry_id, 'your_turn', 0, v_entry.notify);
  perform public._sync_queue(v_entry.queue_id);
  return v_entry;
end $$;

create function public.call_next(p_queue_id uuid) returns public.queue_entries
language plpgsql security definer set search_path = '' as $$
declare
  v_id uuid;
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  if not public.owns_queue(p_queue_id) then raise exception 'queue_not_found'; end if;
  perform 1 from public.queues where id = p_queue_id for update;
  select id into v_id from public.queue_entries
   where queue_id = p_queue_id and status = 'waiting'
   order by ticket limit 1;
  if v_id is null then raise exception 'queue_empty'; end if;
  return public.call_entry(v_id);
end $$;

create function public.serve_entry(p_entry_id uuid) returns public.queue_entries
language plpgsql security definer set search_path = '' as $$
declare
  v_entry public.queue_entries := public._lock_owned_entry(p_entry_id);
begin
  if v_entry.status not in ('waiting', 'called') then raise exception 'entry_not_active'; end if;

  update public.queue_entries
     set status = 'served', called_at = coalesce(called_at, now()), served_at = now(), ended_at = now()
   where id = p_entry_id
  returning * into v_entry;

  perform public._sync_queue(v_entry.queue_id);
  return v_entry;
end $$;

-- Remove someone from the line; p_no_show marks a called person who never came.
create function public.remove_entry(p_entry_id uuid, p_no_show boolean default false) returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_entry public.queue_entries := public._lock_owned_entry(p_entry_id);
begin
  if v_entry.status not in ('waiting', 'called') then raise exception 'entry_not_active'; end if;

  update public.queue_entries
     set status = case when p_no_show then 'no_show'::public.entry_status else 'removed'::public.entry_status end,
         ended_at = now()
   where id = p_entry_id;

  perform public._notify_entry(p_entry_id, case when p_no_show then 'no_show' else 'removed' end, 0, v_entry.notify);
  perform public._sync_queue(v_entry.queue_id);
end $$;

-- Release everyone still in line (with a notification) and pause the queue.
create function public._close_queue(p_queue_id uuid) returns integer
language plpgsql security definer set search_path = '' as $$
declare
  r       record;
  v_count integer := 0;
begin
  perform 1 from public.queues where id = p_queue_id for update;
  for r in
    select id, notify from public.queue_entries
     where queue_id = p_queue_id and status in ('waiting', 'called')
     order by ticket
  loop
    update public.queue_entries set status = 'removed', ended_at = now() where id = r.id;
    perform public._notify_entry(r.id, 'queue_closed', 0, r.notify);
    v_count := v_count + 1;
  end loop;
  update public.queues set is_active = false, next_ticket = 1 where id = p_queue_id;
  perform public._sync_queue(p_queue_id);
  return v_count;
end $$;

create function public.close_queue(p_queue_id uuid) returns integer
language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  if not public.owns_queue(p_queue_id) then raise exception 'queue_not_found'; end if;
  return public._close_queue(p_queue_id);
end $$;

-- Deleting a queue tells the people still waiting in it.
create function public._before_queue_delete() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  r record;
begin
  for r in
    select id, notify from public.queue_entries
     where queue_id = old.id and status in ('waiting', 'called') and user_id is not null
  loop
    perform public._notify_entry(r.id, 'queue_closed', 0, r.notify);
  end loop;
  return old;
end $$;

create trigger queues_before_delete before delete on public.queues
  for each row execute function public._before_queue_delete();

-- A queue that is re-opened (or whose size changes) gets fresh numbers.
create function public._after_queue_settings() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.avg_service_minutes is distinct from old.avg_service_minutes
     or new.is_active is distinct from old.is_active then
    perform public._sync_queue(new.id);
  end if;
  return null;
end $$;

create trigger queues_after_settings after update of avg_service_minutes, is_active on public.queues
  for each row execute function public._after_queue_settings();

-- ---------------------------------------------------------------------------
-- Account deletion (Google Play requires an in-app path)
-- ---------------------------------------------------------------------------
create function public.delete_my_account() returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_uid uuid := auth.uid();
  r     record;
begin
  if v_uid is null then raise exception 'not_authenticated'; end if;

  for r in select id, queue_id from public.queue_entries
            where user_id = v_uid and status in ('waiting', 'called') loop
    perform 1 from public.queues where id = r.queue_id for update;
    update public.queue_entries set status = 'left', ended_at = now() where id = r.id;
    perform public._sync_queue(r.queue_id);
  end loop;

  for r in select q.id from public.queues q join public.businesses b on b.id = q.business_id
            where b.owner_id = v_uid loop
    perform public._close_queue(r.id);
  end loop;

  delete from auth.users where id = v_uid;
end $$;

-- ---------------------------------------------------------------------------
-- Privileges
-- ---------------------------------------------------------------------------
revoke execute on function
  public._almost_threshold(), public._sync_queue(uuid), public._lock_owned_entry(uuid),
  public._close_queue(uuid), public._before_queue_delete(), public._after_queue_settings()
  from public, anon, authenticated;

revoke execute on function
  public.join_queue(uuid), public.leave_queue(uuid), public.set_entry_notify(uuid, boolean),
  public.my_entries(), public.browse_queues(double precision, double precision, double precision, text, integer),
  public.add_walk_in(uuid, text, text), public.call_entry(uuid), public.call_next(uuid),
  public.serve_entry(uuid), public.remove_entry(uuid, boolean), public.close_queue(uuid),
  public.delete_my_account()
  from public, anon;

grant execute on function
  public.join_queue(uuid), public.leave_queue(uuid), public.set_entry_notify(uuid, boolean),
  public.my_entries(), public.browse_queues(double precision, double precision, double precision, text, integer),
  public.add_walk_in(uuid, text, text), public.call_entry(uuid), public.call_next(uuid),
  public.serve_entry(uuid), public.remove_entry(uuid, boolean), public.close_queue(uuid),
  public.delete_my_account()
  to authenticated;

-- ===========================================================================
-- 20261208000400_realtime_and_maintenance.sql
-- ===========================================================================
-- Realtime: the app listens to these tables. Realtime applies RLS, so a
-- customer only receives their own entries and notifications, and an owner
-- their own queues' entries. Queue rows (counts, now serving) are public to
-- signed-in users, which is how customers see the line move.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.queues, public.queue_entries, public.notifications;
  else
    raise notice 'publication supabase_realtime not found: skipped';
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- Nightly maintenance
--   * entries still "in line" after 16 hours become no_show (forgotten lines)
--   * queues with nobody in line restart at ticket 1
--   * finished entries and notifications older than 30 days are deleted
--   * daily numbers (served today, average wait) are recomputed
-- ---------------------------------------------------------------------------
create function public.nightly_maintenance() returns void
language plpgsql security definer set search_path = '' as $$
declare
  r record;
begin
  update public.queue_entries
     set status = 'no_show', ended_at = now()
   where status in ('waiting', 'called') and joined_at < now() - interval '16 hours';

  delete from public.queue_entries
   where status not in ('waiting', 'called') and coalesce(ended_at, joined_at) < now() - interval '30 days';

  delete from public.notifications where created_at < now() - interval '30 days';

  update public.queues q set next_ticket = 1
   where not exists (select 1 from public.queue_entries e
                      where e.queue_id = q.id and e.status in ('waiting', 'called'));

  for r in select id from public.queues loop
    perform public._sync_queue(r.id);
  end loop;
end $$;

revoke execute on function public.nightly_maintenance() from public, anon, authenticated;

-- Schedule it with pg_cron when available (every Supabase project has it;
-- the guard keeps plain Postgres test runs working). 02:30 UTC = 03:30 Algiers.
do $$
begin
  create extension if not exists pg_cron;
  perform cron.schedule('qnow-nightly-maintenance', '30 2 * * *', 'select public.nightly_maintenance()');
exception when others then
  raise notice 'pg_cron not available (%): run select public.nightly_maintenance() yourself', sqlerrm;
end $$;

-- ===========================================================================
-- 20261208000500_public_stats_and_keep_alive.sql
-- ===========================================================================
-- Public numbers for the website, and a keep-alive for the free plan.
--
-- Supabase pauses Free-plan projects after a week without real requests. A
-- pg_cron job calls this project's own REST API every 4 hours (through the
-- public gateway, like the app does), so the project stays awake even when
-- nobody uses the app. It needs two Vault secrets (docs/SUPABASE_SETUP.md):
--   qnow_functions_url  https://<ref>.supabase.co/functions/v1  (already used for push)
--   qnow_anon_key       the publishable key (public, the same one the app ships)

-- Aggregate, anonymous numbers only: safe for the public website.
create function public.public_stats() returns json
language sql stable security definer set search_path = '' as $$
  select json_build_object(
    'businesses',     (select count(*) from public.businesses),
    'queues_open',    (select count(*) from public.queues where is_active),
    'people_waiting', (select coalesce(sum(waiting_count), 0) from public.queues),
    'served_today',   (select coalesce(sum(served_today), 0) from public.queues),
    'at',             now()
  )
$$;

revoke execute on function public.public_stats() from public;
grant execute on function public.public_stats() to anon, authenticated;

create function public.keep_alive_ping() returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_url text;
  v_key text;
begin
  begin
    execute $q$select decrypted_secret from vault.decrypted_secrets where name = 'qnow_functions_url'$q$ into v_url;
    execute $q$select decrypted_secret from vault.decrypted_secrets where name = 'qnow_anon_key'$q$ into v_key;
  exception when others then
    return;
  end;
  if v_url is null or v_key is null then
    return;
  end if;

  execute 'select net.http_post(url := $1, body := $2, headers := $3, timeout_milliseconds := 10000)'
    using replace(rtrim(v_url, '/'), '/functions/v1', '') || '/rest/v1/rpc/public_stats',
          '{}'::jsonb,
          jsonb_build_object('Content-Type', 'application/json', 'apikey', v_key);
end $$;

revoke execute on function public.keep_alive_ping() from public, anon, authenticated;

do $$
begin
  perform cron.schedule('qnow-keep-alive', '17 */4 * * *', 'select public.keep_alive_ping()');
exception when others then
  raise notice 'pg_cron not available (%): keep-alive not scheduled', sqlerrm;
end $$;

-- ===========================================================================
-- 20261208000600_cron_housekeeping.sql
-- ===========================================================================
-- Housekeeping for the scheduled jobs: pg_cron keeps a row per run in
-- cron.job_run_details forever. Keep one week of history.
create function public.cron_housekeeping() returns void
language plpgsql security definer set search_path = '' as $$
begin
  delete from cron.job_run_details where end_time < now() - interval '7 days';
end $$;

revoke execute on function public.cron_housekeeping() from public, anon, authenticated;

do $$
begin
  perform cron.schedule('qnow-cron-housekeeping', '45 3 * * 0', 'select public.cron_housekeeping()');
exception when others then
  raise notice 'pg_cron not available (%): housekeeping not scheduled', sqlerrm;
end $$;
