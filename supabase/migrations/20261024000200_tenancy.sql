-- =============================================================================
-- Tenancy: profiles, businesses (tenants), memberships, platform admins.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- profiles: one row per auth user, created by trigger on signup.
-- -----------------------------------------------------------------------------
create table public.profiles (
  id          uuid primary key references auth.users (id) on delete cascade,
  full_name   text not null default '' check (char_length(full_name) <= 120),
  phone       public.e164_phone,
  language    public.language_code not null default 'en',
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);

-- -----------------------------------------------------------------------------
-- businesses: the tenant. Everything else hangs off business_id.
-- -----------------------------------------------------------------------------
create table public.businesses (
  id                           uuid primary key default gen_random_uuid(),
  slug                         text not null unique
                               check (slug ~ '^[a-z0-9][a-z0-9-]{1,46}[a-z0-9]$'
                                      and slug not in ('api', 'admin', 'app', 'www', 'manage', 'help',
                                                       'login', 'signup', 'support', 'static', 'assets')),
  name                         text not null check (char_length(btrim(name)) between 2 and 120),
  business_type                public.business_type not null,
  description                  text check (char_length(description) <= 1000),
  phone                        public.e164_phone,
  email                        public.email_address,
  address_line                 text check (char_length(address_line) <= 200),
  city                         text check (char_length(city) <= 100),
  region                       text check (char_length(region) <= 100),
  postal_code                  text check (char_length(postal_code) <= 20),
  country_code                 public.country_code not null,
  latitude                     double precision check (latitude between -90 and 90),
  longitude                    double precision check (longitude between -180 and 180),
  timezone                     text not null check (private.is_valid_timezone(timezone)),
  currency                     public.currency_code not null,
  default_language             public.language_code not null default 'en',

  -- Booking rules
  booking_enabled              boolean not null default true,
  auto_confirm                 boolean not null default true,
  slot_interval_minutes        integer not null default 15
                               check (slot_interval_minutes in (5, 10, 15, 20, 30, 45, 60)),
  min_notice_minutes           integer not null default 60 check (min_notice_minutes between 0 and 10080),
  max_advance_days             integer not null default 60 check (max_advance_days between 1 and 365),
  cancellation_notice_minutes  integer not null default 120 check (cancellation_notice_minutes between 0 and 10080),
  max_active_bookings_per_customer integer not null default 3
                               check (max_active_bookings_per_customer between 1 and 50),

  -- Reminders
  reminders_enabled            boolean not null default true,
  reminder_offsets_minutes     integer[] not null default '{1440,120}'
                               check (cardinality(reminder_offsets_minutes) <= 5
                                      and array_position(reminder_offsets_minutes, null) is null
                                      and 5 <= all (reminder_offsets_minutes)
                                      and 20160 >= all (reminder_offsets_minutes)),
  default_reminder_channel     public.reminder_channel not null default 'sms',

  created_by                   uuid references auth.users (id) on delete set null,
  created_at                   timestamptz not null default now(),
  updated_at                   timestamptz not null default now(),
  deleted_at                   timestamptz,

  check ((latitude is null) = (longitude is null))
);

comment on column public.businesses.reminder_offsets_minutes is
  'Send a reminder this many minutes before each appointment. Default: 24h and 2h.';
comment on column public.businesses.slug is
  'Public booking link: <PUBLIC_BOOKING_URL>/<slug>';

-- -----------------------------------------------------------------------------
-- memberships: which users can act for which business, and how.
-- -----------------------------------------------------------------------------
create table public.memberships (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null references public.businesses (id) on delete cascade,
  user_id      uuid not null references auth.users (id) on delete cascade,
  role         public.member_role not null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  unique (business_id, user_id)
);
create index memberships_user_id_idx on public.memberships (user_id);

-- -----------------------------------------------------------------------------
-- platform_admins: you, the platform operator. Granted only by SQL / service role.
-- -----------------------------------------------------------------------------
create table public.platform_admins (
  user_id     uuid primary key references auth.users (id) on delete cascade,
  created_at  timestamptz not null default now()
);

-- -----------------------------------------------------------------------------
-- Membership helpers used by RLS policies.
--
-- Policies call these as `business_id in (select private.member_business_ids())`
-- so Postgres evaluates the membership lookup once per query, not once per row.
-- -----------------------------------------------------------------------------
create function private.is_platform_admin()
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (select 1 from public.platform_admins where user_id = (select auth.uid()));
$$;

-- Businesses the current user belongs to with one of p_roles. Platform admins get all.
create function private.member_business_ids(p_roles public.member_role[] default '{owner,staff}')
returns setof uuid
language sql
stable
security definer
set search_path = ''
as $$
  select m.business_id
    from public.memberships m
   where m.user_id = (select auth.uid())
     and m.role = any (p_roles)
  union
  select b.id
    from public.businesses b
   where (select private.is_platform_admin());
$$;

create function private.is_member(p_business_id uuid, p_roles public.member_role[] default '{owner,staff}')
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select p_business_id in (select private.member_business_ids(p_roles));
$$;

revoke execute on function private.is_platform_admin() from public;
revoke execute on function private.member_business_ids(public.member_role[]) from public;
revoke execute on function private.is_member(uuid, public.member_role[]) from public;
grant execute on function private.is_platform_admin() to authenticated, service_role;
grant execute on function private.member_business_ids(public.member_role[]) to authenticated, service_role;
grant execute on function private.is_member(uuid, public.member_role[]) to authenticated, service_role;

-- -----------------------------------------------------------------------------
-- Triggers
-- -----------------------------------------------------------------------------
create function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  insert into public.profiles (id, full_name, language)
  values (
    new.id,
    left(btrim(coalesce(new.raw_user_meta_data ->> 'full_name', '')), 120),
    case when new.raw_user_meta_data ->> 'language' in ('en', 'fr', 'ar')
         then new.raw_user_meta_data ->> 'language'
         else 'en' end
  );
  return new;
end;
$$;
revoke execute on function private.handle_new_user() from public;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function private.handle_new_user();

-- A business must always keep at least one owner. Cascaded deletes (from
-- deleting the business or the user) are allowed through.
create function private.protect_last_owner()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if pg_trigger_depth() > 1 then
    return coalesce(new, old);
  end if;
  if old.role = 'owner' and (tg_op = 'DELETE' or new.role <> 'owner' or new.business_id <> old.business_id) then
    if not exists (
      select 1 from public.memberships
       where business_id = old.business_id and role = 'owner' and id <> old.id
    ) then
      perform private.fail('last_owner', 'A business needs at least one owner.');
    end if;
  end if;
  return coalesce(new, old);
end;
$$;
revoke execute on function private.protect_last_owner() from public;

create trigger memberships_protect_last_owner
  before update or delete on public.memberships
  for each row execute function private.protect_last_owner();

create trigger profiles_set_updated_at before update on public.profiles
  for each row execute function private.set_updated_at();
create trigger businesses_set_updated_at before update on public.businesses
  for each row execute function private.set_updated_at();
create trigger memberships_set_updated_at before update on public.memberships
  for each row execute function private.set_updated_at();

-- -----------------------------------------------------------------------------
-- Privileges and RLS
-- -----------------------------------------------------------------------------
alter table public.profiles enable row level security;
alter table public.businesses enable row level security;
alter table public.memberships enable row level security;
alter table public.platform_admins enable row level security;

revoke all on public.profiles, public.businesses, public.memberships, public.platform_admins
  from anon, authenticated;

grant select on public.profiles to authenticated;
grant update (full_name, phone, language) on public.profiles to authenticated;

grant select on public.businesses to authenticated;
grant update (name, business_type, description, phone, email, address_line, city, region, postal_code,
              country_code, latitude, longitude, timezone, currency, default_language,
              booking_enabled, auto_confirm, slot_interval_minutes, min_notice_minutes, max_advance_days,
              cancellation_notice_minutes, max_active_bookings_per_customer, reminders_enabled,
              reminder_offsets_minutes, default_reminder_channel, slug, deleted_at)
  on public.businesses to authenticated;

grant select, delete on public.memberships to authenticated;
grant update (role) on public.memberships to authenticated;

grant select on public.platform_admins to authenticated;

-- profiles: you see and edit your own; you also see co-members' names.
create policy profiles_select on public.profiles
  for select to authenticated
  using (
    id = (select auth.uid())
    or exists (
      select 1 from public.memberships m
       where m.user_id = profiles.id
         and m.business_id in (select private.member_business_ids())
    )
  );
create policy profiles_update_own on public.profiles
  for update to authenticated
  using (id = (select auth.uid()))
  with check (id = (select auth.uid()));

-- businesses: members read, owners edit. Creation goes through create_business().
create policy businesses_select_member on public.businesses
  for select to authenticated
  using (id in (select private.member_business_ids()));
create policy businesses_update_owner on public.businesses
  for update to authenticated
  using (id in (select private.member_business_ids('{owner}')))
  with check (id in (select private.member_business_ids('{owner}')));

-- memberships: members see who is on the team; owners change roles and remove
-- people; anyone can leave. New members join through invitations.
create policy memberships_select_member on public.memberships
  for select to authenticated
  using (business_id in (select private.member_business_ids()));
create policy memberships_update_owner on public.memberships
  for update to authenticated
  using (business_id in (select private.member_business_ids('{owner}')))
  with check (business_id in (select private.member_business_ids('{owner}')));
create policy memberships_delete_owner_or_self on public.memberships
  for delete to authenticated
  using (
    user_id = (select auth.uid())
    or business_id in (select private.member_business_ids('{owner}'))
  );

create policy platform_admins_select_admin on public.platform_admins
  for select to authenticated
  using ((select private.is_platform_admin()));
