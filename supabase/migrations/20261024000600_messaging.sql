-- =============================================================================
-- Outbound messages: confirmations, reminders and staff push notifications.
--
-- Rows are queued by a trigger on appointments, then picked up every minute by
-- the dispatch-reminders Edge Function (see claim_due_reminders). Each send
-- attempt is logged in reminder_attempts; failures retry with backoff.
-- =============================================================================

create table public.reminders (
  id                     uuid primary key default gen_random_uuid(),
  business_id            uuid not null references public.businesses (id) on delete cascade,
  appointment_id         uuid not null references public.appointments (id) on delete cascade,
  kind                   public.message_kind not null,
  channel                public.reminder_channel not null check (channel <> 'none'),
  recipient_customer_id  uuid references public.customers (id) on delete cascade,
  recipient_user_id      uuid references auth.users (id) on delete cascade,
  offset_minutes         integer check (offset_minutes > 0),
  scheduled_for          timestamptz not null,
  status                 public.message_status not null default 'queued',
  attempts               integer not null default 0 check (attempts >= 0),
  max_attempts           integer not null default 5 check (max_attempts between 1 and 20),
  next_attempt_at        timestamptz not null,
  locked_at              timestamptz,
  provider               text check (char_length(provider) <= 40),
  provider_message_id    text check (char_length(provider_message_id) <= 200),
  last_error             text check (char_length(last_error) <= 2000),
  sent_at                timestamptz,
  delivered_at           timestamptz,
  failed_at              timestamptz,
  created_at             timestamptz not null default now(),
  updated_at             timestamptz not null default now(),
  check (num_nonnulls(recipient_customer_id, recipient_user_id) = 1),
  check ((kind = 'reminder') = (offset_minutes is not null)),
  check ((kind in ('staff_new_booking', 'staff_cancelled', 'staff_rescheduled')) = (recipient_user_id is not null)),
  check (recipient_user_id is null or channel = 'push')
);
create index reminders_due_idx on public.reminders (next_attempt_at) where status = 'queued';
create index reminders_appointment_idx on public.reminders (appointment_id);
create index reminders_business_idx on public.reminders (business_id, created_at desc);
create unique index reminders_provider_message_key on public.reminders (provider, provider_message_id)
  where provider_message_id is not null;
-- At most one live reminder per appointment and offset.
create unique index reminders_one_live_reminder on public.reminders (appointment_id, offset_minutes)
  where kind = 'reminder' and status in ('queued', 'sending');

comment on column public.reminders.attempts is 'Retry count: number of send attempts so far.';

create table public.reminder_attempts (
  id                   bigint generated always as identity primary key,
  reminder_id          uuid not null references public.reminders (id) on delete cascade,
  business_id          uuid not null references public.businesses (id) on delete cascade,
  attempt              integer not null check (attempt > 0),
  succeeded            boolean not null,
  provider             text check (char_length(provider) <= 40),
  provider_message_id  text check (char_length(provider_message_id) <= 200),
  error                text check (char_length(error) <= 2000),
  duration_ms          integer check (duration_ms >= 0),
  created_at           timestamptz not null default now()
);
create index reminder_attempts_reminder_idx on public.reminder_attempts (reminder_id);
create index reminder_attempts_failures_idx on public.reminder_attempts (business_id, created_at desc)
  where not succeeded;

-- FCM registration tokens for the owner/staff app.
create table public.devices (
  id            uuid primary key default gen_random_uuid(),
  user_id       uuid not null references auth.users (id) on delete cascade,
  token         text not null unique check (char_length(token) between 20 and 4096),
  platform      text not null check (platform in ('android', 'ios', 'web')),
  last_seen_at  timestamptz not null default now(),
  created_at    timestamptz not null default now()
);
create index devices_user_idx on public.devices (user_id);

create trigger reminders_set_updated_at before update on public.reminders
  for each row execute function private.set_updated_at();

-- -----------------------------------------------------------------------------
-- Queue messages when an appointment is created, confirmed, moved or cancelled.
-- -----------------------------------------------------------------------------
create function private.queue_appointment_messages()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_actor text := private.current_actor();
  v_business record;
  v_customer record;
  v_was_active boolean := tg_op = 'UPDATE' and old.status in ('pending', 'confirmed');
  v_is_active boolean := new.status in ('pending', 'confirmed');
  v_moved boolean := tg_op = 'UPDATE'
                     and (new.start_at is distinct from old.start_at or new.staff_id is distinct from old.staff_id);
  v_status_changed boolean := tg_op = 'UPDATE' and new.status is distinct from old.status;
  -- Customers have no app, so 'push' and 'none' both mean: do not message.
  v_can_message boolean;
  v_customer_kind public.message_kind;
  v_staff_kind public.message_kind;
begin
  select b.reminders_enabled, b.reminder_offsets_minutes
    into v_business
    from public.businesses b
   where b.id = new.business_id;

  select c.id, c.reminder_channel
    into v_customer
    from public.customers c
   where c.id = new.customer_id;

  v_can_message := v_customer.reminder_channel not in ('none', 'push');

  -- 1. Timed reminders no longer apply once the appointment moves or ends.
  if tg_op = 'UPDATE' and (v_moved or (v_was_active and not v_is_active)) then
    update public.reminders
       set status = 'cancelled', last_error = 'superseded', locked_at = null
     where appointment_id = new.id
       and kind = 'reminder'
       and status = 'queued';
  end if;

  -- 2. A one-off message to the customer about what just happened.
  if tg_op = 'INSERT' then
    if v_is_active then
      v_customer_kind := case when new.status = 'confirmed' then 'booking_confirmed' else 'booking_received' end;
    end if;
  elsif v_status_changed then
    if old.status = 'pending' and new.status = 'confirmed' then
      v_customer_kind := 'booking_confirmed';
    elsif new.status = 'cancelled' and v_actor <> 'customer' then
      v_customer_kind := 'cancelled';
    elsif v_is_active and not v_was_active then
      v_customer_kind := case when new.status = 'confirmed' then 'booking_confirmed' else 'booking_received' end;
    end if;
  elsif v_moved and v_is_active then
    v_customer_kind := 'rescheduled';
  end if;

  if v_customer_kind is not null and v_can_message then
    insert into public.reminders
      (business_id, appointment_id, kind, channel, recipient_customer_id, scheduled_for, next_attempt_at)
    values
      (new.business_id, new.id, v_customer_kind, v_customer.reminder_channel, v_customer.id, now(), now());
  end if;

  -- 3. Timed reminders before the start, skipping any whose time has passed.
  if v_is_active and v_can_message and v_business.reminders_enabled
     and (tg_op = 'INSERT' or v_moved or not v_was_active) then
    insert into public.reminders
      (business_id, appointment_id, kind, channel, recipient_customer_id, offset_minutes,
       scheduled_for, next_attempt_at)
    select new.business_id, new.id, 'reminder', v_customer.reminder_channel, v_customer.id, o.minutes,
           new.start_at - make_interval(mins => o.minutes),
           new.start_at - make_interval(mins => o.minutes)
      from unnest(v_business.reminder_offsets_minutes) as o (minutes)
     where new.start_at - make_interval(mins => o.minutes) > now()
       and not exists (
         select 1 from public.reminders r
          where r.appointment_id = new.id
            and r.kind = 'reminder'
            and r.offset_minutes = o.minutes
            and r.status in ('queued', 'sending')
       );
  end if;

  -- 4. Push to the owners and the assigned staff member when the customer acted.
  if v_actor = 'customer' then
    v_staff_kind := case
      when tg_op = 'INSERT' then 'staff_new_booking'
      when v_status_changed and new.status = 'cancelled' then 'staff_cancelled'
      when v_moved then 'staff_rescheduled'
    end;

    if v_staff_kind is not null then
      insert into public.reminders
        (business_id, appointment_id, kind, channel, recipient_user_id, scheduled_for, next_attempt_at,
         max_attempts)
      select new.business_id, new.id, v_staff_kind, 'push', u.user_id, now(), now(), 3
        from (
          select m.user_id from public.memberships m
           where m.business_id = new.business_id and m.role = 'owner'
          union
          select s.user_id from public.staff s
           where s.id = new.staff_id and s.user_id is not null
        ) as u
       where exists (select 1 from public.devices d where d.user_id = u.user_id);
    end if;
  end if;

  return null;
end;
$$;
revoke execute on function private.queue_appointment_messages() from public;

create trigger appointments_queue_messages
  after insert or update of status, start_at, staff_id on public.appointments
  for each row execute function private.queue_appointment_messages();

-- -----------------------------------------------------------------------------
-- Device registration (the app calls these after login / on token refresh).
-- A token moves to whoever registers it last: devices change hands.
-- -----------------------------------------------------------------------------
create function public.register_device(p_token text, p_platform text)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if (select auth.uid()) is null then
    perform private.fail('not_authenticated');
  end if;
  insert into public.devices (user_id, token, platform)
  values ((select auth.uid()), p_token, p_platform)
  on conflict (token) do update
    set user_id = excluded.user_id, platform = excluded.platform, last_seen_at = now();
end;
$$;

create function public.unregister_device(p_token text)
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.devices where token = p_token and user_id = (select auth.uid());
$$;

revoke execute on function public.register_device(text, text) from public, anon;
revoke execute on function public.unregister_device(text) from public, anon;
grant execute on function public.register_device(text, text) to authenticated;
grant execute on function public.unregister_device(text) to authenticated;

-- -----------------------------------------------------------------------------
-- Privileges and RLS: members can see delivery status; nobody writes directly.
-- -----------------------------------------------------------------------------
alter table public.reminders enable row level security;
alter table public.reminder_attempts enable row level security;
alter table public.devices enable row level security;

revoke all on public.reminders, public.reminder_attempts, public.devices from anon, authenticated;

grant select on public.reminders, public.reminder_attempts to authenticated;
grant select, delete on public.devices to authenticated;

create policy reminders_select_member on public.reminders
  for select to authenticated
  using (business_id in (select private.member_business_ids()));
create policy reminder_attempts_select_member on public.reminder_attempts
  for select to authenticated
  using (business_id in (select private.member_business_ids()));
create policy devices_select_own on public.devices
  for select to authenticated
  using (user_id = (select auth.uid()));
create policy devices_delete_own on public.devices
  for delete to authenticated
  using (user_id = (select auth.uid()));
