-- =============================================================================
-- Message dispatch, used by the dispatch-reminders Edge Function (service role).
--
-- Every minute the worker:
--   1. claim_due_reminders()  -> due rows move queued -> sending (SKIP LOCKED,
--                                so overlapping runs never send twice)
--   2. sends each one through the configured provider
--   3. complete_reminder()    -> sent, or back to queued with backoff, or failed
-- Provider delivery receipts arrive through record_delivery_status().
-- =============================================================================

-- Backoff after attempt n: 1 min, 5 min, 15 min, 1 h, then 3 h.
create function private.retry_delay(p_attempt integer)
returns interval
language sql
immutable
set search_path = ''
as $$
  select (array[interval '1 minute', interval '5 minutes', interval '15 minutes',
                interval '1 hour', interval '3 hours'])[least(greatest(p_attempt, 1), 5)];
$$;
revoke execute on function private.retry_delay(integer) from public;

create function public.claim_due_reminders(p_limit integer default 25)
returns table (msg jsonb)
language plpgsql
security definer
set search_path = ''
as $$
begin
  -- Recover rows a crashed worker left behind.
  update public.reminders
     set status = 'queued', locked_at = null, next_attempt_at = now()
   where status = 'sending' and locked_at < now() - interval '10 minutes';

  -- Timed reminders are pointless once the appointment started or ended.
  update public.reminders r
     set status = 'cancelled', last_error = 'expired'
    from public.appointments a
   where a.id = r.appointment_id
     and r.status = 'queued'
     and r.kind = 'reminder'
     and (a.start_at <= now() or a.status not in ('pending', 'confirmed'));

  return query
  with due as (
    select r.id
      from public.reminders r
     where r.status = 'queued' and r.next_attempt_at <= now()
     order by r.next_attempt_at
     limit greatest(1, least(coalesce(p_limit, 25), 200))
     for update skip locked
  ),
  claimed as (
    update public.reminders r
       set status = 'sending', locked_at = now(), attempts = r.attempts + 1
      from due
     where r.id = due.id
    returning r.*
  )
  select jsonb_build_object(
    'id', c.id,
    'kind', c.kind,
    'channel', c.channel,
    'attempt', c.attempts,
    'max_attempts', c.max_attempts,
    'offset_minutes', c.offset_minutes,
    'business_id', c.business_id,
    'appointment', jsonb_build_object(
      'id', a.id, 'status', a.status, 'start_at', a.start_at, 'end_at', a.end_at,
      'price_cents', a.price_cents, 'currency', a.currency
    ),
    'service_name', s.name,
    'staff_name', st.display_name,
    'business', jsonb_build_object(
      'name', b.name, 'slug', b.slug, 'timezone', b.timezone, 'country_code', b.country_code, 'phone', b.phone,
      'address_line', b.address_line, 'city', b.city, 'default_language', b.default_language
    ),
    'customer', case when cu.id is null then null else jsonb_build_object(
      'full_name', cu.full_name, 'phone', cu.phone, 'email', cu.email
    ) end,
    'recipient_user_id', c.recipient_user_id,
    'push_tokens', case when c.recipient_user_id is null then null else coalesce(
      (select jsonb_agg(d.token) from public.devices d where d.user_id = c.recipient_user_id), '[]'::jsonb
    ) end,
    'language', coalesce(cu.language,
                         (select p.language from public.profiles p where p.id = c.recipient_user_id),
                         b.default_language)
  )
  from claimed c
  join public.appointments a on a.id = c.appointment_id
  join public.services s on s.id = a.service_id
  join public.staff st on st.id = a.staff_id
  join public.businesses b on b.id = c.business_id
  left join public.customers cu on cu.id = c.recipient_customer_id;
end;
$$;

-- Record the outcome of one send attempt. Returns the reminder's new status.
create function public.complete_reminder(
  p_reminder_id          uuid,
  p_success              boolean,
  p_provider             text default null,
  p_provider_message_id  text default null,
  p_error                text default null,
  p_retryable            boolean default true,
  p_duration_ms          integer default null
)
returns public.message_status
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_reminder public.reminders%rowtype;
  v_status public.message_status;
begin
  select * into v_reminder from public.reminders where id = p_reminder_id for update;
  if not found then
    perform private.fail('reminder_not_found');
  end if;
  if v_reminder.status <> 'sending' then
    -- Already completed (or cancelled meanwhile): keep the first outcome.
    return v_reminder.status;
  end if;

  insert into public.reminder_attempts
    (reminder_id, business_id, attempt, succeeded, provider, provider_message_id, error, duration_ms)
  values
    (v_reminder.id, v_reminder.business_id, v_reminder.attempts, p_success, left(p_provider, 40),
     left(p_provider_message_id, 200), left(p_error, 2000), greatest(p_duration_ms, 0));

  if p_success then
    v_status := 'sent';
    update public.reminders
       set status = v_status, sent_at = now(), locked_at = null, last_error = null,
           provider = left(p_provider, 40), provider_message_id = left(p_provider_message_id, 200)
     where id = v_reminder.id;
  elsif p_retryable and v_reminder.attempts < v_reminder.max_attempts then
    v_status := 'queued';
    update public.reminders
       set status = v_status, locked_at = null, last_error = left(p_error, 2000),
           provider = left(p_provider, 40),
           next_attempt_at = now() + private.retry_delay(v_reminder.attempts)
     where id = v_reminder.id;
  else
    v_status := 'failed';
    update public.reminders
       set status = v_status, failed_at = now(), locked_at = null, last_error = left(p_error, 2000),
           provider = left(p_provider, 40)
     where id = v_reminder.id;
  end if;
  return v_status;
end;
$$;

-- Count one paid message (SMS/WhatsApp/email) against the plan.
-- Returns false, without counting, when the monthly allowance is used up.
create function public.consume_message_quota(p_business_id uuid)
returns boolean
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_limits record;
  v_period date := private.current_usage_period(p_business_id);
  v_count integer;
begin
  select * into v_limits from private.business_limits(p_business_id);
  if not found or not v_limits.can_operate then
    return false;
  end if;

  insert into public.usage_counters as u (business_id, period_start, messages_count)
  values (p_business_id, v_period, 0)
  on conflict (business_id, period_start) do nothing;

  update public.usage_counters u
     set messages_count = u.messages_count + 1, updated_at = now()
   where u.business_id = p_business_id
     and u.period_start = v_period
     and (v_limits.max_messages_per_month is null or u.messages_count < v_limits.max_messages_per_month)
  returning u.messages_count into v_count;

  return v_count is not null;
end;
$$;

-- Delivery receipt from a provider webhook.
create function public.record_delivery_status(
  p_provider             text,
  p_provider_message_id  text,
  p_status               text,
  p_error                text default null
)
returns integer
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_rows integer;
begin
  if p_status = 'delivered' then
    update public.reminders
       set status = 'delivered', delivered_at = coalesce(delivered_at, now())
     where provider = p_provider and provider_message_id = p_provider_message_id
       and status in ('sent', 'delivered');
  elsif p_status = 'failed' then
    update public.reminders
       set status = 'failed', failed_at = coalesce(failed_at, now()), last_error = left(p_error, 2000)
     where provider = p_provider and provider_message_id = p_provider_message_id
       and status in ('sent', 'delivered');
  else
    return 0;
  end if;
  get diagnostics v_rows = row_count;
  return v_rows;
end;
$$;

-- FCM said a token is dead (app uninstalled, token rotated).
create function public.remove_device_token(p_token text)
returns void
language sql
security definer
set search_path = ''
as $$
  delete from public.devices where token = p_token;
$$;

create function public.cleanup_expired_data()
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  delete from private.rate_limits where window_start < now() - interval '1 day';
  delete from public.appointment_tokens where expires_at < now() - interval '7 days';
  delete from public.reminder_attempts where created_at < now() - interval '180 days';
end;
$$;

revoke execute on function public.claim_due_reminders(integer) from public, anon, authenticated;
revoke execute on function public.complete_reminder(uuid, boolean, text, text, text, boolean, integer)
  from public, anon, authenticated;
revoke execute on function public.consume_message_quota(uuid) from public, anon, authenticated;
revoke execute on function public.record_delivery_status(text, text, text, text) from public, anon, authenticated;
revoke execute on function public.remove_device_token(text) from public, anon, authenticated;
revoke execute on function public.cleanup_expired_data() from public, anon, authenticated;

grant execute on function public.claim_due_reminders(integer) to service_role;
grant execute on function public.complete_reminder(uuid, boolean, text, text, text, boolean, integer)
  to service_role;
grant execute on function public.consume_message_quota(uuid) to service_role;
grant execute on function public.record_delivery_status(text, text, text, text) to service_role;
grant execute on function public.remove_device_token(text) to service_role;
grant execute on function public.cleanup_expired_data() to service_role;
