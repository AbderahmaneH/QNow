-- Realtime: the app listens to these tables. Realtime applies RLS, so a
-- customer only receives their own entries and notifications, and an owner
-- their own queues' entries. Queue rows (counts, now serving) are public to
-- signed-in users, which is how customers see the line move.
do $$
begin
  if exists (select 1 from pg_publication where pubname = 'supabase_realtime') then
    alter publication supabase_realtime add table public.queues, public.queue_entries, public.notifications;
  else
    raise notice 'publication supabase_realtime not found: skipped';
  end if;
end $$;

-- ---------------------------------------------------------------------------
-- Nightly maintenance
--   * entries still "in line" after 16 hours become no_show (forgotten lines)
--   * queues with nobody in line restart at ticket 1
--   * finished entries and notifications older than 30 days are deleted
--   * daily numbers (served today, average wait) are recomputed
-- ---------------------------------------------------------------------------
create function public.nightly_maintenance() returns void
language plpgsql security definer set search_path = '' as $$
declare
  r record;
begin
  update public.queue_entries
     set status = 'no_show', ended_at = now()
   where status in ('waiting', 'called') and joined_at < now() - interval '16 hours';

  delete from public.queue_entries
   where status not in ('waiting', 'called') and coalesce(ended_at, joined_at) < now() - interval '30 days';

  delete from public.notifications where created_at < now() - interval '30 days';

  update public.queues q set next_ticket = 1
   where not exists (select 1 from public.queue_entries e
                      where e.queue_id = q.id and e.status in ('waiting', 'called'));

  for r in select id from public.queues loop
    perform public._sync_queue(r.id);
  end loop;
end $$;

revoke execute on function public.nightly_maintenance() from public, anon, authenticated;

-- Schedule it with pg_cron when available (every Supabase project has it;
-- the guard keeps plain Postgres test runs working). 02:30 UTC = 03:30 Algiers.
do $$
begin
  create extension if not exists pg_cron;
  perform cron.schedule('qnow-nightly-maintenance', '30 2 * * *', 'select public.nightly_maintenance()');
exception when others then
  raise notice 'pg_cron not available (%): run select public.nightly_maintenance() yourself', sqlerrm;
end $$;
