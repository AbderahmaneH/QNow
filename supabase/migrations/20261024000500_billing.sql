-- =============================================================================
-- Subscriptions and usage limits.
--
-- Provider-agnostic: provider/provider_* columns hold the IDs of whichever
-- payment provider you connect later. Until then a platform admin sets plan
-- and status by hand. Limits are enforced in the database, so neither the app
-- nor the public booking page can bypass them.
-- =============================================================================

create table public.plans (
  id                          text primary key check (id ~ '^[a-z0-9_]{2,32}$'),
  name                        text not null check (char_length(name) between 1 and 80),
  price_cents                 bigint not null default 0 check (price_cents >= 0),
  currency                    public.currency_code not null,
  billing_interval            text not null default 'month' check (billing_interval in ('month', 'year')),
  -- null = unlimited
  max_staff                   integer check (max_staff > 0),
  max_appointments_per_month  integer check (max_appointments_per_month > 0),
  max_messages_per_month      integer check (max_messages_per_month >= 0),
  is_public                   boolean not null default true,
  sort_order                  integer not null default 0,
  created_at                  timestamptz not null default now(),
  updated_at                  timestamptz not null default now()
);

-- Every new business starts on this plan (see create_business). Paid plans are
-- yours to define; seed.sql adds examples for local development.
insert into public.plans (id, name, price_cents, currency, max_staff, max_appointments_per_month,
                          max_messages_per_month, is_public, sort_order)
values ('trial', 'Free trial', 0, 'USD', 3, 300, 300, false, 0);

create table public.subscriptions (
  id                        uuid primary key default gen_random_uuid(),
  business_id               uuid not null unique references public.businesses (id) on delete cascade,
  plan_id                   text not null references public.plans (id),
  status                    public.subscription_status not null default 'trialing',
  trial_ends_at             timestamptz,
  current_period_start      timestamptz not null default now(),
  current_period_end        timestamptz,
  cancel_at_period_end      boolean not null default false,
  provider                  text check (char_length(provider) <= 40),
  provider_customer_id      text check (char_length(provider_customer_id) <= 200),
  provider_subscription_id  text check (char_length(provider_subscription_id) <= 200),
  created_at                timestamptz not null default now(),
  updated_at                timestamptz not null default now(),
  check (status <> 'trialing' or trial_ends_at is not null),
  check (current_period_end is null or current_period_end > current_period_start)
);

comment on column public.subscriptions.current_period_end is 'Renewal date.';

-- Usage per business per calendar month, in the business timezone.
create table public.usage_counters (
  business_id         uuid not null references public.businesses (id) on delete cascade,
  period_start        date not null check (extract(day from period_start) = 1),
  appointments_count  integer not null default 0 check (appointments_count >= 0),
  messages_count      integer not null default 0 check (messages_count >= 0),
  updated_at          timestamptz not null default now(),
  primary key (business_id, period_start)
);

create trigger plans_set_updated_at before update on public.plans
  for each row execute function private.set_updated_at();
create trigger subscriptions_set_updated_at before update on public.subscriptions
  for each row execute function private.set_updated_at();

-- -----------------------------------------------------------------------------
-- Limit helpers
-- -----------------------------------------------------------------------------

-- Whether the business may take bookings, and its plan limits.
-- Trials run until trial_ends_at. Paid plans keep working for a 7-day grace
-- period after the renewal date so a late payment does not cut a business off.
create function private.business_limits(p_business_id uuid)
returns table (
  can_operate                 boolean,
  max_staff                   integer,
  max_appointments_per_month  integer,
  max_messages_per_month      integer
)
language sql
stable
security definer
set search_path = ''
as $$
  select
    case s.status
      when 'trialing' then s.trial_ends_at > now()
      when 'active' then s.current_period_end is null or s.current_period_end + interval '7 days' > now()
      when 'past_due' then s.current_period_end is null or s.current_period_end + interval '7 days' > now()
      else false
    end,
    p.max_staff,
    p.max_appointments_per_month,
    p.max_messages_per_month
  from public.subscriptions s
  join public.plans p on p.id = s.plan_id
  where s.business_id = p_business_id;
$$;
revoke execute on function private.business_limits(uuid) from public;

create function private.current_usage_period(p_business_id uuid)
returns date
language sql
stable
security definer
set search_path = ''
as $$
  select date_trunc('month', now() at time zone b.timezone)::date
    from public.businesses b
   where b.id = p_business_id;
$$;
revoke execute on function private.current_usage_period(uuid) from public;

create function private.enforce_appointment_quota()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_limits record;
  v_count integer;
begin
  select * into v_limits from private.business_limits(new.business_id);
  if not found or not v_limits.can_operate then
    perform private.fail('subscription_inactive', 'This business is not taking bookings right now.');
  end if;

  insert into public.usage_counters as u (business_id, period_start, appointments_count)
  values (new.business_id, private.current_usage_period(new.business_id), 1)
  on conflict (business_id, period_start)
  do update set appointments_count = u.appointments_count + 1, updated_at = now()
  returning u.appointments_count into v_count;

  if v_limits.max_appointments_per_month is not null and v_count > v_limits.max_appointments_per_month then
    perform private.fail('plan_limit_appointments', 'Monthly appointment limit reached for this plan.');
  end if;
  return new;
end;
$$;
revoke execute on function private.enforce_appointment_quota() from public;

create trigger appointments_enforce_quota
  before insert on public.appointments
  for each row execute function private.enforce_appointment_quota();

create function private.enforce_staff_limit()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_limits record;
  v_active integer;
begin
  -- Only check when a staff member becomes active (new, restored or re-enabled).
  if new.deleted_at is not null or not new.is_active then
    return new;
  end if;
  if tg_op = 'UPDATE' and old.deleted_at is null and old.is_active then
    return new;
  end if;

  select * into v_limits from private.business_limits(new.business_id);
  if not found then
    perform private.fail('subscription_inactive', 'This business has no subscription.');
  end if;
  if v_limits.max_staff is null then
    return new;
  end if;

  select count(*) into v_active
    from public.staff
   where business_id = new.business_id
     and deleted_at is null
     and is_active
     and id <> new.id;

  if v_active + 1 > v_limits.max_staff then
    perform private.fail('plan_limit_staff', 'Staff limit reached for this plan.');
  end if;
  return new;
end;
$$;
revoke execute on function private.enforce_staff_limit() from public;

create trigger staff_enforce_limit
  before insert or update of deleted_at, is_active on public.staff
  for each row execute function private.enforce_staff_limit();

-- -----------------------------------------------------------------------------
-- Privileges and RLS
-- -----------------------------------------------------------------------------
alter table public.plans enable row level security;
alter table public.subscriptions enable row level security;
alter table public.usage_counters enable row level security;

revoke all on public.plans, public.subscriptions, public.usage_counters from anon, authenticated;

grant select on public.plans to authenticated;
grant select on public.subscriptions to authenticated;
grant update (plan_id, status, trial_ends_at, current_period_start, current_period_end,
              cancel_at_period_end, provider, provider_customer_id, provider_subscription_id)
  on public.subscriptions to authenticated;
grant select on public.usage_counters to authenticated;

create policy plans_select_all on public.plans
  for select to authenticated
  using (
    is_public
    or id in (select s.plan_id from public.subscriptions s
               where s.business_id in (select private.member_business_ids()))
    or (select private.is_platform_admin())
  );

create policy subscriptions_select_member on public.subscriptions
  for select to authenticated
  using (business_id in (select private.member_business_ids()));
create policy subscriptions_update_admin on public.subscriptions
  for update to authenticated
  using ((select private.is_platform_admin()))
  with check ((select private.is_platform_admin()));

create policy usage_counters_select_member on public.usage_counters
  for select to authenticated
  using (business_id in (select private.member_business_ids()));
