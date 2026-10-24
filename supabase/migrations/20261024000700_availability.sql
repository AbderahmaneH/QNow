-- =============================================================================
-- Availability engine.
--
-- For each local day in [p_from, p_to] (business timezone), each eligible staff
-- member's free time is:
--     (staff hours, or business hours if the staff member has none)
--   ∩ business hours
--   − recurring breaks − time off − business closures
-- A slot start is offered every slot_interval_minutes (aligned to the local
-- clock) when the service fits inside the free time and its buffered range does
-- not overlap another live appointment's buffered range. That is exactly the
-- rule the appointments_no_double_booking constraint enforces.
--
-- Local wall-clock times are turned into instants with `AT TIME ZONE`, so DST
-- changes are handled by Postgres' timezone database: on a spring-forward day,
-- 09:00 Paris is 07:00 UTC; the day before it is 08:00 UTC.
-- =============================================================================

create function private.compute_slots(
  p_business_id            uuid,
  p_service_id             uuid,
  p_from                   date,
  p_to                     date,
  p_staff_id               uuid default null,
  p_public                 boolean default false,
  p_ignore_appointment_id  uuid default null
)
returns table (staff_id uuid, start_at timestamptz, end_at timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
#variable_conflict use_column
declare
  v_business  public.businesses%rowtype;
  v_service   public.services%rowtype;
  v_duration  interval;
  v_before    interval;
  v_after     interval;
  v_step      interval;
  v_earliest  timestamptz;
  v_latest    timestamptz;
begin
  if p_from is null or p_to is null or p_to < p_from then
    perform private.fail('invalid_date_range');
  end if;
  if p_to - p_from > 62 then
    perform private.fail('date_range_too_long', 'At most 62 days per request.');
  end if;

  select * into v_business
    from public.businesses b
   where b.id = p_business_id and b.deleted_at is null;
  if not found then
    perform private.fail('business_not_found');
  end if;
  if p_public and not v_business.booking_enabled then
    return;
  end if;

  select * into v_service
    from public.services s
   where s.id = p_service_id
     and s.business_id = p_business_id
     and s.deleted_at is null
     and s.is_active
     and (not p_public or s.is_public);
  if not found then
    perform private.fail('service_not_found');
  end if;

  v_duration := make_interval(mins => v_service.duration_minutes);
  v_before   := make_interval(mins => v_service.buffer_before_minutes);
  v_after    := make_interval(mins => v_service.buffer_after_minutes);
  v_step     := make_interval(mins => v_business.slot_interval_minutes);
  -- The public page applies notice and horizon rules; the team's own app can
  -- book anything from now on.
  v_earliest := now() + case when p_public then make_interval(mins => v_business.min_notice_minutes)
                             else interval '0' end;
  v_latest   := case when p_public then now() + make_interval(days => v_business.max_advance_days)
                     else 'infinity'::timestamptz end;

  return query
  with days as (
    select d::date as day
      from generate_series(p_from::timestamp, p_to::timestamp, interval '1 day') as d
     where not exists (
       select 1 from public.business_closures c
        where c.business_id = p_business_id
          and d::date between c.starts_on and c.ends_on
     )
  ),
  open_hours as (
    select dd.day,
           range_agg(tstzrange((dd.day + bh.opens_at) at time zone v_business.timezone,
                               (dd.day + bh.closes_at) at time zone v_business.timezone, '[)')) as windows
      from days dd
      join public.business_hours bh
        on bh.business_id = p_business_id
       and bh.weekday = extract(dow from dd.day)
     group by dd.day
  ),
  eligible_staff as (
    select st.id,
           exists (select 1 from public.staff_hours sh where sh.staff_id = st.id) as has_own_hours
      from public.staff st
      join public.staff_services ss on ss.staff_id = st.id and ss.service_id = p_service_id
     where st.business_id = p_business_id
       and st.deleted_at is null
       and st.is_active
       and (not p_public or st.is_bookable)
       and (p_staff_id is null or st.id = p_staff_id)
  ),
  free_windows as (
    select es.id as staff_id,
           oh.day,
           (
             case
               when es.has_own_hours then
                 coalesce((select range_agg(tstzrange((oh.day + sh.starts_at) at time zone v_business.timezone,
                                                      (oh.day + sh.ends_at) at time zone v_business.timezone, '[)'))
                             from public.staff_hours sh
                            where sh.staff_id = es.id
                              and sh.weekday = extract(dow from oh.day)),
                          '{}'::tstzmultirange)
               else oh.windows
             end
             * oh.windows
           )
           - coalesce((select range_agg(tstzrange((oh.day + br.starts_at) at time zone v_business.timezone,
                                                  (oh.day + br.ends_at) at time zone v_business.timezone, '[)'))
                         from public.staff_breaks br
                        where br.staff_id = es.id
                          and br.weekday = extract(dow from oh.day)),
                      '{}'::tstzmultirange)
           - coalesce((select range_agg(tstzrange(t.starts_at, t.ends_at, '[)'))
                         from public.staff_time_off t
                        where t.staff_id = es.id
                          and t.starts_at < ((oh.day + 1)::timestamp at time zone v_business.timezone)
                          and t.ends_at > (oh.day::timestamp at time zone v_business.timezone)),
                      '{}'::tstzmultirange)
             as windows
      from eligible_staff es
      cross join open_hours oh
  ),
  candidates as (
    select fw.staff_id,
           fw.windows,
           (local_start at time zone v_business.timezone) as start_at
      from free_windows fw
      cross join lateral generate_series(fw.day::timestamp,
                                         fw.day::timestamp + interval '1 day' - v_step,
                                         v_step) as local_start
     where not isempty(fw.windows)
  )
  select distinct c.staff_id, c.start_at, c.start_at + v_duration
    from candidates c
   where tstzrange(c.start_at, c.start_at + v_duration, '[)') <@ c.windows
     and c.start_at >= v_earliest
     and c.start_at <= v_latest
     and not exists (
       select 1
         from public.appointments a
        where a.staff_id = c.staff_id
          and a.status in ('pending', 'confirmed')
          and a.id is distinct from p_ignore_appointment_id
          and a.blocked_range && tstzrange(c.start_at - v_before, c.start_at + v_duration + v_after, '[)')
     )
   order by 2, 1;
end;
$$;
revoke execute on function private.compute_slots(uuid, uuid, date, date, uuid, boolean, uuid) from public;

-- Slots for the team's own app (members only).
create function public.get_available_slots(
  p_business_id            uuid,
  p_service_id             uuid,
  p_from                   date,
  p_to                     date,
  p_staff_id               uuid default null,
  p_ignore_appointment_id  uuid default null
)
returns table (staff_id uuid, start_at timestamptz, end_at timestamptz)
language plpgsql
stable
security definer
set search_path = ''
as $$
begin
  if not private.is_member(p_business_id) then
    perform private.fail('not_authorized');
  end if;
  return query
    select * from private.compute_slots(p_business_id, p_service_id, p_from, p_to, p_staff_id, false,
                                        p_ignore_appointment_id);
end;
$$;
revoke execute on function public.get_available_slots(uuid, uuid, date, date, uuid, uuid) from public, anon;
grant execute on function public.get_available_slots(uuid, uuid, date, date, uuid, uuid) to authenticated;
