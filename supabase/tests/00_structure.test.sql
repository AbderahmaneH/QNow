-- Guarantees that must hold for every table and function, including future ones.
begin;
create extension if not exists pgtap with schema extensions;
select plan(7);

select is_empty(
  $$ select c.relname from pg_class c join pg_namespace n on n.oid = c.relnamespace
      where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity $$,
  'every table in public has row level security'
);

select is_empty(
  $$ select table_name, privilege_type from information_schema.role_table_grants
      where grantee = 'anon' and table_schema = 'public' $$,
  'anon has no table privileges'
);

select set_eq(
  $$ select p.proname::text from pg_proc p join pg_namespace n on n.oid = p.pronamespace
      where n.nspname = 'public' and has_function_privilege('anon', p.oid, 'execute') $$,
  array['public_stats'],
  'anon can only read the public, aggregate stats'
);

select set_eq(
  $$ select p.proname::text from pg_proc p join pg_namespace n on n.oid = p.pronamespace
      where n.nspname = 'public' and has_function_privilege('authenticated', p.oid, 'execute') $$,
  array['add_walk_in', 'browse_queues', 'call_entry', 'call_next', 'close_queue', 'delete_my_account',
        'join_queue', 'leave_queue', 'my_business_id', 'my_entries', 'owns_queue', 'public_stats',
        'register_device_token', 'remove_entry', 'serve_entry', 'set_entry_notify',
        'unregister_device_token'],
  'signed-in users can call exactly the app RPCs'
);

select is_empty(
  $$ select p.oid::regprocedure::text from pg_proc p join pg_namespace n on n.oid = p.pronamespace
      where n.nspname = 'public' and p.prosecdef
        and not exists (select 1 from unnest(p.proconfig) c where c like 'search_path=%') $$,
  'every SECURITY DEFINER function pins search_path'
);

select is_empty(
  $$ select table_name, privilege_type from information_schema.role_table_grants
      where grantee = 'authenticated' and table_schema = 'public' and table_name = 'queue_entries'
        and privilege_type in ('INSERT', 'UPDATE', 'DELETE') $$,
  'clients cannot write queue_entries directly'
);

select set_eq(
  $$ select tablename::text from pg_publication_tables where pubname = 'supabase_realtime' $$,
  array['queues', 'queue_entries', 'notifications'],
  'realtime publishes queues, entries and notifications'
);

select * from finish();
rollback;
