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
