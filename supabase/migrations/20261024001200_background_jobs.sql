-- =============================================================================
-- Background jobs (pg_cron + pg_net).
--
--   dispatch-reminders   every minute   -> Edge Function dispatch-reminders
--   cleanup-expired-data daily 03:17 UTC -> cleanup_expired_data()
--
-- The Edge Function URL and shared secret are read from Supabase Vault at run
-- time, so nothing environment-specific is committed. Until both secrets
-- exist, the job does nothing. Create them once per project (SETUP.md):
--
--   select vault.create_secret('https://<project-ref>.supabase.co', 'project_url');
--   select vault.create_secret('<same value as CRON_SECRET>', 'cron_secret');
-- =============================================================================

create function private.invoke_edge_function(p_name text, p_body jsonb default '{}'::jsonb)
returns bigint
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_url text;
  v_secret text;
  v_request_id bigint;
begin
  select decrypted_secret into v_url from vault.decrypted_secrets where name = 'project_url';
  select decrypted_secret into v_secret from vault.decrypted_secrets where name = 'cron_secret';
  if v_url is null or v_secret is null then
    raise log 'invoke_edge_function(%): vault secrets project_url / cron_secret are not set', p_name;
    return null;
  end if;

  select net.http_post(
    url := rtrim(v_url, '/') || '/functions/v1/' || p_name,
    headers := jsonb_build_object('Content-Type', 'application/json', 'x-cron-secret', v_secret),
    body := p_body,
    timeout_milliseconds := 55000
  ) into v_request_id;
  return v_request_id;
end;
$$;
revoke execute on function private.invoke_edge_function(text, jsonb) from public;

do $$
begin
  if not exists (select 1 from pg_available_extensions where name = 'pg_cron')
     or not exists (select 1 from pg_available_extensions where name = 'pg_net') then
    raise notice 'pg_cron / pg_net not available here: background jobs not scheduled';
    return;
  end if;

  create extension if not exists pg_net;
  create extension if not exists pg_cron;

  perform cron.schedule('dispatch-reminders', '* * * * *',
                        $job$ select private.invoke_edge_function('dispatch-reminders') $job$);
  perform cron.schedule('cleanup-expired-data', '17 3 * * *',
                        $job$ select public.cleanup_expired_data() $job$);
end;
$$;
