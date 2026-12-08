-- Notifications: an in-app inbox plus push delivery.
--
-- Flow: queue RPCs insert a row in public.notifications (text already in the
-- customer's language) -> the AFTER INSERT trigger asks the send-push Edge
-- Function (via pg_net) to deliver it with Firebase Cloud Messaging -> the
-- function records push_status. The app also listens to this table through
-- Realtime, so alerts still reach an open app when push is not configured.

-- pg_net ships with every Supabase project. The guard only lets this file run
-- on plain Postgres (the local PGlite tests), where push is simply skipped.
do $$
begin
  create extension if not exists pg_net with schema extensions;
exception when others then
  raise notice 'pg_net is not available (%): push dispatch will be skipped', sqlerrm;
end $$;

create table public.notifications (
  id           bigint generated always as identity primary key,
  user_id      uuid not null references public.profiles (id) on delete cascade,
  kind         text not null check (kind in ('almost_turn', 'your_turn', 'removed', 'no_show', 'queue_closed')),
  title        text not null,
  body         text not null,
  data         jsonb not null default '{}'::jsonb,
  read_at      timestamptz,
  push_status  text not null default 'pending' check (push_status in ('pending', 'sent', 'failed', 'skipped')),
  push_error   text,
  created_at   timestamptz not null default now()
);
create index notifications_user_idx on public.notifications (user_id, created_at desc);

create table public.device_tokens (
  token       text primary key check (char_length(token) between 20 and 4096),
  user_id     uuid not null references public.profiles (id) on delete cascade,
  platform    text not null default 'android' check (platform in ('android', 'ios', 'web')),
  created_at  timestamptz not null default now(),
  updated_at  timestamptz not null default now()
);
create index device_tokens_user_idx on public.device_tokens (user_id);

alter table public.notifications enable row level security;
alter table public.device_tokens enable row level security;

create policy notifications_select_own on public.notifications
  for select to authenticated using (user_id = auth.uid());
create policy notifications_update_own on public.notifications
  for update to authenticated using (user_id = auth.uid()) with check (user_id = auth.uid());
create policy notifications_delete_own on public.notifications
  for delete to authenticated using (user_id = auth.uid());

create policy device_tokens_select_own on public.device_tokens
  for select to authenticated using (user_id = auth.uid());

revoke all on public.notifications, public.device_tokens from anon, authenticated;
grant select, delete on public.notifications to authenticated;
grant update (read_at) on public.notifications to authenticated;
grant select on public.device_tokens to authenticated;
grant all on public.notifications, public.device_tokens to service_role;

-- ---------------------------------------------------------------------------
-- Device tokens: a token belongs to whoever signed in on that device last.
-- ---------------------------------------------------------------------------
create function public.register_device_token(p_token text, p_platform text default 'android')
returns void language plpgsql security definer set search_path = '' as $$
begin
  if auth.uid() is null then raise exception 'not_authenticated'; end if;
  insert into public.device_tokens (token, user_id, platform)
  values (p_token, auth.uid(), case when p_platform in ('android', 'ios', 'web') then p_platform else 'android' end)
  on conflict (token) do update
    set user_id = excluded.user_id, platform = excluded.platform, updated_at = now();
end $$;

create function public.unregister_device_token(p_token text)
returns void language sql security definer set search_path = '' as $$
  delete from public.device_tokens where token = p_token and user_id = auth.uid();
$$;

-- ---------------------------------------------------------------------------
-- Text in the customer's language
-- ---------------------------------------------------------------------------
create function public._notification_text(
  p_kind text, p_locale text, p_business text, p_queue text, p_ahead integer default 0,
  out title text, out body text
) language plpgsql immutable set search_path = '' as $$
declare
  b text := coalesce(p_business, '');
  q text := coalesce(p_queue, '');
  n integer := greatest(coalesce(p_ahead, 0), 0);
begin
  if p_locale = 'fr' then
    case p_kind
      when 'almost_turn' then
        title := 'C''est bientôt votre tour';
        body := case when n = 0 then format('Vous êtes le prochain chez %s · %s. Mettez-vous en route.', b, q)
                     when n = 1 then format('1 personne devant vous chez %s · %s. Mettez-vous en route.', b, q)
                     else format('%s personnes devant vous chez %s · %s. Mettez-vous en route.', n, b, q) end;
      when 'your_turn' then
        title := 'C''est votre tour !';
        body := format('%s vous attend · %s.', b, q);
      when 'removed' then
        title := 'Retiré de la file';
        body := format('%s vous a retiré de la file %s.', b, q);
      when 'no_show' then
        title := 'Tour manqué';
        body := format('%s a marqué votre tour comme manqué (%s).', b, q);
      else
        title := 'File fermée';
        body := format('%s a fermé la file %s. Votre place a été libérée.', b, q);
    end case;
  elsif p_locale = 'ar' then
    case p_kind
      when 'almost_turn' then
        title := 'اقترب دورك';
        body := case when n = 0 then format('أنت التالي في %s · %s. ابدأ بالتوجه إلى هناك.', b, q)
                     when n = 1 then format('أمامك شخص واحد في %s · %s. ابدأ بالتوجه إلى هناك.', b, q)
                     else format('أمامك %s أشخاص في %s · %s. ابدأ بالتوجه إلى هناك.', n, b, q) end;
      when 'your_turn' then
        title := 'حان دورك!';
        body := format('%s بانتظارك · %s.', b, q);
      when 'removed' then
        title := 'تمت إزالتك من الطابور';
        body := format('قام %s بإزالتك من طابور %s.', b, q);
      when 'no_show' then
        title := 'فاتك دورك';
        body := format('سجّل %s أنك فوّت دورك في %s.', b, q);
      else
        title := 'تم إغلاق الطابور';
        body := format('أغلق %s طابور %s. تم تحرير مكانك.', b, q);
    end case;
  else
    case p_kind
      when 'almost_turn' then
        title := 'Almost your turn';
        body := case when n = 0 then format('You''re next at %s · %s. Start heading over.', b, q)
                     when n = 1 then format('1 person ahead of you at %s · %s. Start heading over.', b, q)
                     else format('%s people ahead of you at %s · %s. Start heading over.', n, b, q) end;
      when 'your_turn' then
        title := 'It''s your turn!';
        body := format('%s is ready for you · %s.', b, q);
      when 'removed' then
        title := 'Removed from the queue';
        body := format('%s removed you from %s.', b, q);
      when 'no_show' then
        title := 'Turn missed';
        body := format('%s marked your turn at %s as missed.', b, q);
      else
        title := 'Queue closed';
        body := format('%s closed %s. Your place was released.', b, q);
    end case;
  end if;
end $$;

-- Insert a notification for the person behind an entry (no-op for walk-ins).
-- p_push = false keeps it in the inbox only.
create function public._notify_entry(p_entry_id uuid, p_kind text, p_ahead integer default 0, p_push boolean default true)
returns void language plpgsql security definer set search_path = '' as $$
declare
  r record;
  t record;
begin
  select e.id, e.user_id, e.queue_id, e.ticket, q.name as queue_name, b.name as business_name,
         b.id as business_id, p.locale
    into r
    from public.queue_entries e
    join public.queues q on q.id = e.queue_id
    join public.businesses b on b.id = q.business_id
    join public.profiles p on p.id = e.user_id
   where e.id = p_entry_id;
  if not found then return; end if;

  select * into t from public._notification_text(p_kind, r.locale, r.business_name, r.queue_name, p_ahead);

  insert into public.notifications (user_id, kind, title, body, data, push_status)
  values (r.user_id, p_kind, t.title, t.body,
          jsonb_build_object('entry_id', r.id, 'queue_id', r.queue_id, 'business_id', r.business_id,
                             'queue_name', r.queue_name, 'business_name', r.business_name, 'ahead', p_ahead),
          case when p_push then 'pending' else 'skipped' end);
end $$;

-- ---------------------------------------------------------------------------
-- Push dispatch: hand the new row to the send-push Edge Function.
-- Needs two Vault secrets (see docs/SUPABASE_SETUP.md):
--   qnow_functions_url  https://<project-ref>.supabase.co/functions/v1
--   qnow_push_secret    same value as the PUSH_WEBHOOK_SECRET function secret
-- Without them the row is marked skipped and the app's Realtime listener is
-- the only delivery path. A failure here never rolls back the queue action.
-- ---------------------------------------------------------------------------
create function public._dispatch_push() returns trigger
language plpgsql security definer set search_path = '' as $$
declare
  v_url    text;
  v_secret text;
begin
  if new.push_status <> 'pending' then
    return new;
  end if;

  if not exists (select 1 from public.device_tokens d where d.user_id = new.user_id) then
    update public.notifications set push_status = 'skipped', push_error = 'no registered device'
     where id = new.id;
    return new;
  end if;

  begin
    execute $q$select decrypted_secret from vault.decrypted_secrets where name = 'qnow_functions_url'$q$ into v_url;
    execute $q$select decrypted_secret from vault.decrypted_secrets where name = 'qnow_push_secret'$q$ into v_secret;
  exception when others then
    v_url := null;
  end;

  if v_url is null or v_secret is null then
    update public.notifications set push_status = 'skipped', push_error = 'push not configured'
     where id = new.id;
    return new;
  end if;

  execute 'select net.http_post(url := $1, body := $2, headers := $3, timeout_milliseconds := 8000)'
    using rtrim(v_url, '/') || '/send-push',
          jsonb_build_object('notification_id', new.id),
          jsonb_build_object('Content-Type', 'application/json', 'x-qnow-secret', v_secret);
  return new;
exception when others then
  update public.notifications set push_status = 'failed', push_error = left(sqlerrm, 300)
   where id = new.id;
  return new;
end $$;

create trigger notifications_dispatch_push
  after insert on public.notifications
  for each row execute function public._dispatch_push();

revoke execute on function public._notification_text(text, text, text, text, integer),
  public._notify_entry(uuid, text, integer, boolean), public._dispatch_push()
  from public, anon, authenticated;
revoke execute on function public.register_device_token(text, text),
  public.unregister_device_token(text) from public, anon;
grant execute on function public.register_device_token(text, text),
  public.unregister_device_token(text) to authenticated;
