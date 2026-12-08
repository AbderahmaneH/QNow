-- Housekeeping for the scheduled jobs: pg_cron keeps a row per run in
-- cron.job_run_details forever. Keep one week of history.
create function public.cron_housekeeping() returns void
language plpgsql security definer set search_path = '' as $$
begin
  delete from cron.job_run_details where end_time < now() - interval '7 days';
end $$;

revoke execute on function public.cron_housekeeping() from public, anon, authenticated;

do $$
begin
  perform cron.schedule('qnow-cron-housekeeping', '45 3 * * 0', 'select public.cron_housekeeping()');
exception when others then
  raise notice 'pg_cron not available (%): housekeeping not scheduled', sqlerrm;
end $$;
