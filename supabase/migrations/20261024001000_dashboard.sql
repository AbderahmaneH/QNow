-- =============================================================================
-- Owner dashboard figures. Lists (today's schedule, upcoming, customers) are
-- plain RLS-protected selects from the app; this function adds the aggregates.
--
-- "Happened" = completed, or still confirmed/pending after its end time (the
-- business forgot to mark it). Revenue is an estimate from booked prices.
-- =============================================================================

create function public.get_dashboard_stats(p_business_id uuid, p_days integer default 30)
returns jsonb
language plpgsql
stable
security definer
set search_path = ''
as $$
declare
  v_business      public.businesses%rowtype;
  v_today         date;
  v_today_start   timestamptz;
  v_today_end     timestamptz;
  v_period_start  timestamptz;
  v_result        jsonb;
begin
  if not private.is_member(p_business_id) then
    perform private.fail('not_authorized');
  end if;
  if p_days not between 1 and 366 then
    perform private.fail('invalid_period');
  end if;

  select * into v_business from public.businesses where id = p_business_id;
  v_today        := (now() at time zone v_business.timezone)::date;
  v_today_start  := v_today::timestamp at time zone v_business.timezone;
  v_today_end    := (v_today + 1)::timestamp at time zone v_business.timezone;
  v_period_start := now() - make_interval(days => p_days);

  with appts as (
    select a.*,
           a.status = 'completed'
             or (a.status in ('pending', 'confirmed') and a.end_at <= now()) as happened
      from public.appointments a
     where a.business_id = p_business_id
       and a.start_at >= least(v_period_start, v_today_start)
       and a.start_at < greatest(now() + interval '7 days', v_today_end)
  ),
  agg as (
    select
      count(*) filter (where start_at >= v_today_start and start_at < v_today_end
                         and status <> 'cancelled') as today_total,
      count(*) filter (where start_at >= now() and start_at < v_today_end
                         and status in ('pending', 'confirmed')) as today_remaining,
      count(*) filter (where start_at >= now() and start_at < now() + interval '7 days'
                         and status in ('pending', 'confirmed')) as upcoming_7d,
      count(*) filter (where start_at >= now() and status = 'pending') as pending_confirmation,
      count(*) filter (where start_at >= v_period_start and start_at < now() and happened) as period_happened,
      count(*) filter (where start_at >= v_period_start and start_at < now() and status = 'no_show')
        as period_no_shows,
      count(*) filter (where start_at >= v_period_start and start_at < now() and status = 'cancelled')
        as period_cancelled,
      coalesce(sum(price_cents) filter (where start_at >= v_period_start and start_at < now() and happened), 0)
        as period_revenue_cents,
      coalesce(sum(price_cents) filter (where start_at >= v_today_start and start_at < v_today_end
                                          and status in ('pending', 'confirmed', 'completed')), 0)
        as today_revenue_cents,
      coalesce(sum(price_cents) filter (where start_at >= now() and start_at < now() + interval '7 days'
                                          and status in ('pending', 'confirmed')), 0)
        as upcoming_7d_revenue_cents
    from appts
  )
  select jsonb_build_object(
    'currency', v_business.currency,
    'timezone', v_business.timezone,
    'period_days', p_days,
    'today_total', agg.today_total,
    'today_remaining', agg.today_remaining,
    'upcoming_7d', agg.upcoming_7d,
    'pending_confirmation', agg.pending_confirmation,
    'period_happened', agg.period_happened,
    'period_no_shows', agg.period_no_shows,
    'period_cancelled', agg.period_cancelled,
    'no_show_rate', case when agg.period_happened + agg.period_no_shows = 0 then null
                         else round(agg.period_no_shows::numeric
                                    / (agg.period_happened + agg.period_no_shows), 4) end,
    'period_revenue_cents', agg.period_revenue_cents,
    'today_revenue_cents', agg.today_revenue_cents,
    'upcoming_7d_revenue_cents', agg.upcoming_7d_revenue_cents,
    'total_customers', (select count(*) from public.customers c
                         where c.business_id = p_business_id and c.deleted_at is null),
    'new_customers', (select count(*) from public.customers c
                       where c.business_id = p_business_id and c.deleted_at is null
                         and c.created_at >= v_period_start),
    'failed_messages_7d', (select count(*) from public.reminders r
                            where r.business_id = p_business_id and r.status = 'failed'
                              and r.created_at >= now() - interval '7 days')
  )
  into v_result
  from agg;

  return v_result;
end;
$$;

revoke execute on function public.get_dashboard_stats(uuid, integer) from public, anon;
grant execute on function public.get_dashboard_stats(uuid, integer) to authenticated;
