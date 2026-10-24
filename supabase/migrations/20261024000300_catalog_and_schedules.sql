-- =============================================================================
-- What a business sells (services), who performs it (staff), and when
-- (business hours, staff hours, breaks, time off, closures).
--
-- Child tables reference parents through (business_id, id) composite foreign
-- keys. RLS alone would still let an owner of business A insert a row pointing
-- at business B's staff id; the composite key makes that impossible.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- services
-- -----------------------------------------------------------------------------
create table public.services (
  id                     uuid primary key default gen_random_uuid(),
  business_id            uuid not null references public.businesses (id) on delete cascade,
  name                   text not null check (char_length(btrim(name)) between 1 and 120),
  description            text check (char_length(description) <= 1000),
  duration_minutes       integer not null check (duration_minutes between 5 and 720),
  -- Money is stored in minor units of the business currency (e.g. cents).
  price_cents            bigint not null default 0 check (price_cents >= 0),
  deposit_cents          bigint check (deposit_cents > 0 and deposit_cents <= price_cents),
  buffer_before_minutes  integer not null default 0 check (buffer_before_minutes between 0 and 240),
  buffer_after_minutes   integer not null default 0 check (buffer_after_minutes between 0 and 240),
  is_active              boolean not null default true,
  is_public              boolean not null default true,
  sort_order             integer not null default 0,
  color                  public.hex_color,
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  deleted_at             timestamptz,
  unique (business_id, id)
);
create index services_business_id_idx on public.services (business_id) where deleted_at is null;

comment on column public.services.is_public is 'Shown on the public booking page.';

-- -----------------------------------------------------------------------------
-- staff: people whose time can be booked. user_id links a staff member to a
-- login, but it is optional: many small businesses never give staff accounts.
-- -----------------------------------------------------------------------------
create table public.staff (
  id            uuid primary key default gen_random_uuid(),
  business_id   uuid not null references public.businesses (id) on delete cascade,
  user_id       uuid references auth.users (id) on delete set null,
  display_name  text not null check (char_length(btrim(display_name)) between 1 and 80),
  email         public.email_address,
  phone         public.e164_phone,
  bio           text check (char_length(bio) <= 500),
  color         public.hex_color,
  is_active     boolean not null default true,
  is_bookable   boolean not null default true,
  sort_order    integer not null default 0,
  created_at    timestamptz not null default now(),
  updated_at    timestamptz not null default now(),
  deleted_at    timestamptz,
  unique (business_id, id),
  unique (business_id, user_id)
);
create index staff_business_id_idx on public.staff (business_id) where deleted_at is null;
create index staff_user_id_idx on public.staff (user_id) where user_id is not null;

comment on column public.staff.is_bookable is 'Customers can pick this person on the public booking page.';

create table public.staff_services (
  business_id  uuid not null,
  staff_id     uuid not null,
  service_id   uuid not null,
  created_at   timestamptz not null default now(),
  primary key (staff_id, service_id),
  foreign key (business_id, staff_id) references public.staff (business_id, id) on delete cascade,
  foreign key (business_id, service_id) references public.services (business_id, id) on delete cascade
);
create index staff_services_service_id_idx on public.staff_services (service_id);
create index staff_services_business_id_idx on public.staff_services (business_id);

-- -----------------------------------------------------------------------------
-- Weekly schedules. weekday follows extract(dow): 0 = Sunday ... 6 = Saturday.
-- Several rows per day are allowed (split shifts) but they may not overlap.
-- Overnight ranges are not supported: end must be after start on the same day.
-- -----------------------------------------------------------------------------
create table public.business_hours (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null references public.businesses (id) on delete cascade,
  weekday      smallint not null check (weekday between 0 and 6),
  opens_at     time not null,
  closes_at    time not null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  check (closes_at > opens_at),
  constraint business_hours_no_overlap exclude using gist (
    business_id with =, weekday with =, private.timerange(opens_at, closes_at) with &&
  )
);

-- If a staff member has no staff_hours rows at all, they work the business
-- hours. Once any row exists, only those rows count (a weekday without rows is
-- a day off), always intersected with the business hours.
create table public.staff_hours (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null,
  staff_id     uuid not null,
  weekday      smallint not null check (weekday between 0 and 6),
  starts_at    time not null,
  ends_at      time not null,
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  check (ends_at > starts_at),
  foreign key (business_id, staff_id) references public.staff (business_id, id) on delete cascade,
  constraint staff_hours_no_overlap exclude using gist (
    staff_id with =, weekday with =, private.timerange(starts_at, ends_at) with &&
  )
);
create index staff_hours_business_id_idx on public.staff_hours (business_id);

-- Recurring weekly breaks (lunch, prayer, ...).
create table public.staff_breaks (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null,
  staff_id     uuid not null,
  weekday      smallint not null check (weekday between 0 and 6),
  starts_at    time not null,
  ends_at      time not null,
  label        text check (char_length(label) <= 80),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  check (ends_at > starts_at),
  foreign key (business_id, staff_id) references public.staff (business_id, id) on delete cascade,
  constraint staff_breaks_no_overlap exclude using gist (
    staff_id with =, weekday with =, private.timerange(starts_at, ends_at) with &&
  )
);
create index staff_breaks_business_id_idx on public.staff_breaks (business_id);

-- One-off absences: days off, vacation, sick leave. Absolute instants.
create table public.staff_time_off (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null,
  staff_id     uuid not null,
  starts_at    timestamptz not null,
  ends_at      timestamptz not null,
  reason       text check (char_length(reason) <= 200),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  check (ends_at > starts_at),
  foreign key (business_id, staff_id) references public.staff (business_id, id) on delete cascade
);
create index staff_time_off_staff_idx on public.staff_time_off (staff_id, starts_at);
create index staff_time_off_business_id_idx on public.staff_time_off (business_id);

-- Whole-business closures (public holidays, renovation), as local dates, inclusive.
create table public.business_closures (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null references public.businesses (id) on delete cascade,
  starts_on    date not null,
  ends_on      date not null,
  reason       text check (char_length(reason) <= 200),
  created_at   timestamptz not null default now(),
  updated_at   timestamptz not null default now(),
  check (ends_on >= starts_on)
);
create index business_closures_business_idx on public.business_closures (business_id, starts_on);

-- -----------------------------------------------------------------------------
-- invitations: an owner invites a teammate by email. When that person signs in
-- with a confirmed email, accept_pending_invitations() creates the membership.
-- -----------------------------------------------------------------------------
create table public.invitations (
  id           uuid primary key default gen_random_uuid(),
  business_id  uuid not null references public.businesses (id) on delete cascade,
  email        public.email_address not null check (email = lower(email)),
  role         public.member_role not null default 'staff',
  staff_id     uuid,
  invited_by   uuid references auth.users (id) on delete set null,
  expires_at   timestamptz not null default (now() + interval '14 days'),
  accepted_at  timestamptz,
  accepted_by  uuid references auth.users (id) on delete set null,
  created_at   timestamptz not null default now(),
  foreign key (business_id, staff_id) references public.staff (business_id, id) on delete set null (staff_id)
);
create unique index invitations_open_unique on public.invitations (business_id, email) where accepted_at is null;
create index invitations_email_idx on public.invitations (email) where accepted_at is null;

-- -----------------------------------------------------------------------------
-- updated_at triggers
-- -----------------------------------------------------------------------------
create trigger services_set_updated_at before update on public.services
  for each row execute function private.set_updated_at();
create trigger staff_set_updated_at before update on public.staff
  for each row execute function private.set_updated_at();
create trigger business_hours_set_updated_at before update on public.business_hours
  for each row execute function private.set_updated_at();
create trigger staff_hours_set_updated_at before update on public.staff_hours
  for each row execute function private.set_updated_at();
create trigger staff_breaks_set_updated_at before update on public.staff_breaks
  for each row execute function private.set_updated_at();
create trigger staff_time_off_set_updated_at before update on public.staff_time_off
  for each row execute function private.set_updated_at();
create trigger business_closures_set_updated_at before update on public.business_closures
  for each row execute function private.set_updated_at();

-- -----------------------------------------------------------------------------
-- Privileges and RLS: members read, owners write.
-- -----------------------------------------------------------------------------
alter table public.services enable row level security;
alter table public.staff enable row level security;
alter table public.staff_services enable row level security;
alter table public.business_hours enable row level security;
alter table public.staff_hours enable row level security;
alter table public.staff_breaks enable row level security;
alter table public.staff_time_off enable row level security;
alter table public.business_closures enable row level security;
alter table public.invitations enable row level security;

revoke all on public.services, public.staff, public.staff_services, public.business_hours,
              public.staff_hours, public.staff_breaks, public.staff_time_off, public.business_closures,
              public.invitations
  from anon, authenticated;

grant select, insert, update, delete on public.services, public.staff, public.staff_services,
  public.business_hours, public.staff_hours, public.staff_breaks, public.staff_time_off,
  public.business_closures
  to authenticated;
grant select, insert, delete on public.invitations to authenticated;

do $$
declare
  t text;
begin
  foreach t in array array['services', 'staff', 'staff_services', 'business_hours', 'staff_hours',
                           'staff_breaks', 'staff_time_off', 'business_closures']
  loop
    execute format(
      'create policy %1$s_select_member on public.%1$I for select to authenticated
         using (business_id in (select private.member_business_ids()))', t);
    execute format(
      'create policy %1$s_insert_owner on public.%1$I for insert to authenticated
         with check (business_id in (select private.member_business_ids(''{owner}'')))', t);
    execute format(
      'create policy %1$s_update_owner on public.%1$I for update to authenticated
         using (business_id in (select private.member_business_ids(''{owner}'')))
         with check (business_id in (select private.member_business_ids(''{owner}'')))', t);
    execute format(
      'create policy %1$s_delete_owner on public.%1$I for delete to authenticated
         using (business_id in (select private.member_business_ids(''{owner}'')))', t);
  end loop;
end;
$$;

-- Staff members may record their own time off.
create policy staff_time_off_insert_self on public.staff_time_off
  for insert to authenticated
  with check (
    business_id in (select private.member_business_ids())
    and staff_id in (select s.id from public.staff s where s.user_id = (select auth.uid()))
  );
create policy staff_time_off_delete_self on public.staff_time_off
  for delete to authenticated
  using (staff_id in (select s.id from public.staff s where s.user_id = (select auth.uid())));

create policy invitations_select_owner on public.invitations
  for select to authenticated
  using (business_id in (select private.member_business_ids('{owner}')));
create policy invitations_insert_owner on public.invitations
  for insert to authenticated
  with check (business_id in (select private.member_business_ids('{owner}')));
create policy invitations_delete_owner on public.invitations
  for delete to authenticated
  using (business_id in (select private.member_business_ids('{owner}')));
