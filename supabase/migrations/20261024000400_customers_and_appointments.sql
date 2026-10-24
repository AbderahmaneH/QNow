-- =============================================================================
-- Customers (per business) and appointments.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- customers: a customer belongs to one business. The same person booking two
-- businesses is two rows, so no business can see another's customer list.
-- -----------------------------------------------------------------------------
create table public.customers (
  id                uuid primary key default gen_random_uuid(),
  business_id       uuid not null references public.businesses (id) on delete cascade,
  full_name         text not null check (char_length(btrim(full_name)) between 1 and 120),
  phone             public.e164_phone,
  email             public.email_address,
  notes             text check (char_length(notes) <= 2000),
  reminder_channel  public.reminder_channel not null default 'sms',
  language          public.language_code,
  created_at        timestamptz not null default now(),
  updated_at        timestamptz not null default now(),
  deleted_at        timestamptz,
  unique (business_id, id),
  -- The chosen reminder channel must have the contact detail it needs.
  check (reminder_channel not in ('sms', 'whatsapp') or phone is not null),
  check (reminder_channel <> 'email' or email is not null)
);
create unique index customers_business_phone_key on public.customers (business_id, phone)
  where phone is not null and deleted_at is null;
create unique index customers_business_email_key on public.customers (business_id, lower(email))
  where email is not null and deleted_at is null;
create index customers_business_name_idx on public.customers (business_id, lower(full_name))
  where deleted_at is null;

comment on column public.customers.language is 'Language for messages; null means the business default.';

-- -----------------------------------------------------------------------------
-- appointments
--
-- Times are absolute instants (UTC). Duration, buffers and price are copied
-- from the service at booking time, so later edits to a service never change
-- past or already-booked appointments.
--
-- blocked_range = [start - buffer_before, end + buffer_after) is maintained by
-- trigger. The exclusion constraint makes double booking impossible for the
-- same staff member, even when two requests race each other.
-- -----------------------------------------------------------------------------
create table public.appointments (
  id                     uuid primary key default gen_random_uuid(),
  business_id            uuid not null references public.businesses (id) on delete cascade,
  staff_id               uuid not null,
  service_id             uuid not null,
  customer_id            uuid not null,
  status                 public.appointment_status not null default 'pending',
  source                 public.appointment_source not null default 'app',
  start_at               timestamptz not null,
  end_at                 timestamptz not null,
  buffer_before_minutes  integer not null default 0 check (buffer_before_minutes between 0 and 240),
  buffer_after_minutes   integer not null default 0 check (buffer_after_minutes between 0 and 240),
  blocked_range          tstzrange not null,
  price_cents            bigint not null default 0 check (price_cents >= 0),
  currency               public.currency_code not null,
  deposit_cents          bigint check (deposit_cents > 0),
  deposit_status         text not null default 'none'
                         check (deposit_status in ('none', 'pending', 'paid', 'refunded', 'waived')),
  customer_note          text check (char_length(customer_note) <= 1000),
  internal_note          text check (char_length(internal_note) <= 2000),
  confirmed_at           timestamptz,
  customer_confirmed_at  timestamptz,
  cancelled_at           timestamptz,
  cancelled_by           text check (cancelled_by in ('customer', 'business', 'system')),
  cancellation_reason    text check (char_length(cancellation_reason) <= 500),
  created_by             uuid references auth.users (id) on delete set null,
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  check (end_at > start_at),
  check (end_at - start_at <= interval '12 hours'),
  check ((status = 'cancelled') = (cancelled_at is not null)),
  unique (business_id, id),
  foreign key (business_id, staff_id) references public.staff (business_id, id),
  foreign key (business_id, service_id) references public.services (business_id, id),
  foreign key (business_id, customer_id) references public.customers (business_id, id),
  constraint appointments_no_double_booking exclude using gist (
    staff_id with =, blocked_range with &&
  ) where (status in ('pending', 'confirmed'))
);
create index appointments_business_start_idx on public.appointments (business_id, start_at);
create index appointments_staff_start_idx on public.appointments (staff_id, start_at);
create index appointments_customer_idx on public.appointments (customer_id, start_at desc);

-- -----------------------------------------------------------------------------
-- appointment_status_history: every status change, who made it and when.
-- -----------------------------------------------------------------------------
create table public.appointment_status_history (
  id              bigint generated always as identity primary key,
  business_id     uuid not null references public.businesses (id) on delete cascade,
  appointment_id  uuid not null references public.appointments (id) on delete cascade,
  from_status     public.appointment_status,
  to_status       public.appointment_status not null,
  actor           text not null check (actor in ('business', 'customer', 'system')),
  changed_by      uuid references auth.users (id) on delete set null,
  note            text check (char_length(note) <= 500),
  created_at      timestamptz not null default now()
);
create index appointment_status_history_appointment_idx
  on public.appointment_status_history (appointment_id, created_at);
create index appointment_status_history_business_idx
  on public.appointment_status_history (business_id, created_at);

-- -----------------------------------------------------------------------------
-- appointment_tokens: secret links that let a customer confirm, cancel or
-- reschedule without an account. Only a SHA-256 hash of the token is stored.
-- -----------------------------------------------------------------------------
create table public.appointment_tokens (
  id              uuid primary key default gen_random_uuid(),
  business_id     uuid not null references public.businesses (id) on delete cascade,
  appointment_id  uuid not null references public.appointments (id) on delete cascade,
  token_hash      bytea not null unique,
  expires_at      timestamptz not null,
  last_used_at    timestamptz,
  created_at      timestamptz not null default now()
);
create index appointment_tokens_appointment_idx on public.appointment_tokens (appointment_id);
create index appointment_tokens_expires_idx on public.appointment_tokens (expires_at);

-- -----------------------------------------------------------------------------
-- Who is acting. Public/customer RPCs set app.actor = 'customer'; otherwise a
-- logged-in user is 'business' and anything else is 'system'.
-- -----------------------------------------------------------------------------
create function private.current_actor()
returns text
language sql
stable
set search_path = ''
as $$
  select coalesce(
    nullif(current_setting('app.actor', true), ''),
    case when (select auth.uid()) is null then 'system' else 'business' end
  );
$$;
revoke execute on function private.current_actor() from public;
grant execute on function private.current_actor() to authenticated, service_role;

-- -----------------------------------------------------------------------------
-- Triggers
-- -----------------------------------------------------------------------------
create function private.appointments_before_write()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.blocked_range := tstzrange(
    new.start_at - make_interval(mins => new.buffer_before_minutes),
    new.end_at + make_interval(mins => new.buffer_after_minutes),
    '[)'
  );

  if tg_op = 'INSERT' or new.status is distinct from old.status then
    if new.status = 'cancelled' then
      new.cancelled_at := coalesce(new.cancelled_at, now());
      new.cancelled_by := coalesce(new.cancelled_by,
                                   case private.current_actor() when 'customer' then 'customer'
                                                                 when 'system' then 'system'
                                                                 else 'business' end);
    elsif tg_op = 'UPDATE' and old.status = 'cancelled' then
      -- Restoring a cancelled appointment.
      new.cancelled_at := null;
      new.cancelled_by := null;
      new.cancellation_reason := null;
    end if;
    if new.status = 'confirmed' then
      new.confirmed_at := coalesce(new.confirmed_at, now());
    end if;
  end if;

  return new;
end;
$$;
revoke execute on function private.appointments_before_write() from public;

create trigger appointments_before_write
  before insert or update on public.appointments
  for each row execute function private.appointments_before_write();

create trigger appointments_set_updated_at before update on public.appointments
  for each row execute function private.set_updated_at();
create trigger customers_set_updated_at before update on public.customers
  for each row execute function private.set_updated_at();

create function private.record_status_change()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  if tg_op = 'INSERT' or new.status is distinct from old.status then
    insert into public.appointment_status_history
      (business_id, appointment_id, from_status, to_status, actor, changed_by, note)
    values (
      new.business_id,
      new.id,
      case when tg_op = 'UPDATE' then old.status end,
      new.status,
      private.current_actor(),
      (select auth.uid()),
      case when new.status = 'cancelled' then new.cancellation_reason end
    );
  end if;
  return null;
end;
$$;
revoke execute on function private.record_status_change() from public;

create trigger appointments_record_status_change
  after insert or update of status on public.appointments
  for each row execute function private.record_status_change();

-- -----------------------------------------------------------------------------
-- Privileges and RLS
--
-- Appointments are created and moved only through RPCs (book_appointment,
-- reschedule_appointment, public booking), which snapshot service details and
-- apply availability rules. Members may change status and notes directly.
-- -----------------------------------------------------------------------------
alter table public.customers enable row level security;
alter table public.appointments enable row level security;
alter table public.appointment_status_history enable row level security;
alter table public.appointment_tokens enable row level security;

revoke all on public.customers, public.appointments, public.appointment_status_history,
              public.appointment_tokens
  from anon, authenticated;

grant select, insert on public.customers to authenticated;
grant update (full_name, phone, email, notes, reminder_channel, language, deleted_at)
  on public.customers to authenticated;

grant select on public.appointments to authenticated;
grant update (status, internal_note, customer_note, cancellation_reason, deposit_status)
  on public.appointments to authenticated;

grant select on public.appointment_status_history to authenticated;
-- appointment_tokens: no client access at all (service role only).

create policy customers_select_member on public.customers
  for select to authenticated
  using (business_id in (select private.member_business_ids()));
create policy customers_insert_member on public.customers
  for insert to authenticated
  with check (business_id in (select private.member_business_ids()));
create policy customers_update_member on public.customers
  for update to authenticated
  using (business_id in (select private.member_business_ids()))
  with check (business_id in (select private.member_business_ids()));

create policy appointments_select_member on public.appointments
  for select to authenticated
  using (business_id in (select private.member_business_ids()));
create policy appointments_update_member on public.appointments
  for update to authenticated
  using (business_id in (select private.member_business_ids()))
  with check (business_id in (select private.member_business_ids()));

create policy appointment_status_history_select_member on public.appointment_status_history
  for select to authenticated
  using (business_id in (select private.member_business_ids()));
