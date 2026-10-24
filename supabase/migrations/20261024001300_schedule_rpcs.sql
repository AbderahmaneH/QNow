-- =============================================================================
-- Atomic edits for the team app.
--
-- Replacing a week of opening hours or a person's services row by row from the
-- client could leave a half-saved state (and no bookable slots) if the
-- connection drops midway. These functions replace them in one transaction.
-- Overlapping ranges are rejected by the tables' exclusion constraints (23P01).
-- =============================================================================

-- p_hours: [{"weekday": 1, "opens_at": "09:00", "closes_at": "18:00"}, ...]
create function public.set_business_hours(p_business_id uuid, p_hours jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
begin
  if not private.is_member(p_business_id, '{owner}') then
    perform private.fail('not_authorized');
  end if;
  delete from public.business_hours where business_id = p_business_id;
  insert into public.business_hours (business_id, weekday, opens_at, closes_at)
  select p_business_id, h.weekday, h.opens_at, h.closes_at
    from jsonb_to_recordset(coalesce(p_hours, '[]'::jsonb)) as h (weekday smallint, opens_at time, closes_at time);
end;
$$;

-- p_hours: [{"weekday", "starts_at", "ends_at"}]; an empty list means the
-- person works the business opening hours.
-- p_breaks: [{"weekday", "starts_at", "ends_at", "label"}]
create function public.set_staff_schedule(p_staff_id uuid, p_hours jsonb, p_breaks jsonb)
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_business_id uuid;
begin
  select business_id into v_business_id from public.staff where id = p_staff_id;
  if v_business_id is null or not private.is_member(v_business_id, '{owner}') then
    perform private.fail('not_authorized');
  end if;

  delete from public.staff_hours where staff_id = p_staff_id;
  insert into public.staff_hours (business_id, staff_id, weekday, starts_at, ends_at)
  select v_business_id, p_staff_id, h.weekday, h.starts_at, h.ends_at
    from jsonb_to_recordset(coalesce(p_hours, '[]'::jsonb)) as h (weekday smallint, starts_at time, ends_at time);

  delete from public.staff_breaks where staff_id = p_staff_id;
  insert into public.staff_breaks (business_id, staff_id, weekday, starts_at, ends_at, label)
  select v_business_id, p_staff_id, b.weekday, b.starts_at, b.ends_at, nullif(btrim(b.label), '')
    from jsonb_to_recordset(coalesce(p_breaks, '[]'::jsonb))
         as b (weekday smallint, starts_at time, ends_at time, label text);
end;
$$;

-- The services one person performs.
create function public.set_staff_services(p_staff_id uuid, p_service_ids uuid[])
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_business_id uuid;
begin
  select business_id into v_business_id from public.staff where id = p_staff_id;
  if v_business_id is null or not private.is_member(v_business_id, '{owner}') then
    perform private.fail('not_authorized');
  end if;
  delete from public.staff_services
   where staff_id = p_staff_id and not (service_id = any (coalesce(p_service_ids, '{}')));
  -- The composite foreign key rejects service ids from another business.
  insert into public.staff_services (business_id, staff_id, service_id)
  select v_business_id, p_staff_id, s
    from unnest(coalesce(p_service_ids, '{}')) as s
  on conflict (staff_id, service_id) do nothing;
end;
$$;

-- The people who perform one service.
create function public.set_service_staff(p_service_id uuid, p_staff_ids uuid[])
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_business_id uuid;
begin
  select business_id into v_business_id from public.services where id = p_service_id;
  if v_business_id is null or not private.is_member(v_business_id, '{owner}') then
    perform private.fail('not_authorized');
  end if;
  delete from public.staff_services
   where service_id = p_service_id and not (staff_id = any (coalesce(p_staff_ids, '{}')));
  insert into public.staff_services (business_id, staff_id, service_id)
  select v_business_id, s, p_service_id
    from unnest(coalesce(p_staff_ids, '{}')) as s
  on conflict (staff_id, service_id) do nothing;
end;
$$;

revoke execute on function public.set_business_hours(uuid, jsonb) from public, anon;
revoke execute on function public.set_staff_schedule(uuid, jsonb, jsonb) from public, anon;
revoke execute on function public.set_staff_services(uuid, uuid[]) from public, anon;
revoke execute on function public.set_service_staff(uuid, uuid[]) from public, anon;
grant execute on function public.set_business_hours(uuid, jsonb) to authenticated;
grant execute on function public.set_staff_schedule(uuid, jsonb, jsonb) to authenticated;
grant execute on function public.set_staff_services(uuid, uuid[]) to authenticated;
grant execute on function public.set_service_staff(uuid, uuid[]) to authenticated;
