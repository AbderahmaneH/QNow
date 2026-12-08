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
