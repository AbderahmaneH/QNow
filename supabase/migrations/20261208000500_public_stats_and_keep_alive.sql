-- Public numbers for the website, and a keep-alive for the free plan.
--
-- Supabase pauses Free-plan projects after a week without real requests. A
-- pg_cron job calls this project's own REST API every 4 hours (through the
-- public gateway, like the app does), so the project stays awake even when
-- nobody uses the app. It needs two Vault secrets (docs/SUPABASE_SETUP.md):
--   qnow_functions_url  https://<ref>.supabase.co/functions/v1  (already used for push)
--   qnow_anon_key       the publishable key (public, the same one the app ships)

-- Aggregate, anonymous numbers only: safe for the public website.
create function public.public_stats() returns json
language sql stable security definer set search_path = '' as $$
  select json_build_object(
    'businesses',     (select count(*) from public.businesses),
    'queues_open',    (select count(*) from public.queues where is_active),
    'people_waiting', (select coalesce(sum(waiting_count), 0) from public.queues),
    'served_today',   (select coalesce(sum(served_today), 0) from public.queues),
    'at',             now()
  )
$$;

revoke execute on function public.public_stats() from public;
grant execute on function public.public_stats() to anon, authenticated;

create function public.keep_alive_ping() returns void
language plpgsql security definer set search_path = '' as $$
declare
  v_url text;
  v_key text;
begin
  begin
    execute $q$select decrypted_secret from vault.decrypted_secrets where name = 'qnow_functions_url'$q$ into v_url;
    execute $q$select decrypted_secret from vault.decrypted_secrets where name = 'qnow_anon_key'$q$ into v_key;
  exception when others then
    return;
  end;
  if v_url is null or v_key is null then
    return;
  end if;

  execute 'select net.http_post(url := $1, body := $2, headers := $3, timeout_milliseconds := 10000)'
    using replace(rtrim(v_url, '/'), '/functions/v1', '') || '/rest/v1/rpc/public_stats',
          '{}'::jsonb,
          jsonb_build_object('Content-Type', 'application/json', 'apikey', v_key);
end $$;

revoke execute on function public.keep_alive_ping() from public, anon, authenticated;

do $$
begin
  perform cron.schedule('qnow-keep-alive', '17 */4 * * *', 'select public.keep_alive_ping()');
exception when others then
  raise notice 'pg_cron not available (%): keep-alive not scheduled', sqlerrm;
end $$;
