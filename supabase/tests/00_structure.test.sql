-- Structural guarantees that must hold for every table and function, including
-- ones added in future migrations.
begin;
create extension if not exists pgtap with schema extensions;
select plan(10);

select is_empty(
  $$ select c.relname
       from pg_class c join pg_namespace n on n.oid = c.relnamespace
      where n.nspname = 'public' and c.relkind = 'r' and not c.relrowsecurity $$,
  'every table in public has row level security enabled'
);

select is_empty(
  $$ select table_name, privilege_type
       from information_schema.role_table_grants
      where grantee = 'anon' and table_schema in ('public', 'private') $$,
  'anon has no table privileges'
);

select is_empty(
  $$ select table_name, column_name
       from information_schema.column_privileges
      where grantee = 'anon' and table_schema in ('public', 'private') $$,
  'anon has no column privileges'
);

select is_empty(
  $$ select p.oid::regprocedure::text
       from pg_proc p join pg_namespace n on n.oid = p.pronamespace
      where n.nspname in ('public', 'private')
        and p.prosrc not like '%range_constructor%'   -- range type constructors, harmless
        and has_function_privilege('anon', p.oid, 'execute') $$,
  'anon cannot execute any function'
);

select set_eq(
  $$ select p.proname::text
       from pg_proc p join pg_namespace n on n.oid = p.pronamespace
      where n.nspname = 'public' and has_function_privilege('authenticated', p.oid, 'execute') $$,
  array['accept_pending_invitations', 'book_appointment', 'create_business', 'get_available_slots',
        'get_dashboard_stats', 'register_device', 'reschedule_appointment', 'set_business_hours',
        'set_service_staff', 'set_staff_schedule', 'set_staff_services', 'unregister_device'],
  'authenticated users can call exactly the team-app RPCs'
);

select set_eq(
  $$ select p.proname::text
       from pg_proc p join pg_namespace n on n.oid = p.pronamespace
      where n.nspname = 'public'
        and has_function_privilege('service_role', p.oid, 'execute')
        and not has_function_privilege('authenticated', p.oid, 'execute') $$,
  array['check_rate_limit', 'claim_due_reminders', 'cleanup_expired_data', 'complete_reminder',
        'consume_message_quota', 'issue_manage_token', 'manage_cancel', 'manage_confirm',
        'manage_get_appointment', 'manage_get_slots', 'manage_reschedule', 'public_create_booking',
        'public_get_business', 'public_get_slots', 'record_delivery_status', 'remove_device_token'],
  'public booking and dispatch RPCs are reserved for the Edge Functions (service role)'
);

select is_empty(
  $$ select p.oid::regprocedure::text
       from pg_proc p join pg_namespace n on n.oid = p.pronamespace
      where n.nspname in ('public', 'private')
        and p.prosecdef
        and not exists (select 1 from unnest(p.proconfig) as c where c like 'search_path=%') $$,
  'every SECURITY DEFINER function pins search_path'
);

select is_empty(
  $$ select c.relname
       from pg_class c join pg_namespace n on n.oid = c.relnamespace
      where n.nspname = 'public' and c.relkind = 'r'
        and c.relname not in ('profiles', 'businesses', 'platform_admins', 'plans', 'devices')
        and not exists (select 1 from pg_attribute a
                         where a.attrelid = c.oid and a.attname = 'business_id' and a.attnotnull) $$,
  'every tenant table carries a NOT NULL business_id'
);

select ok(
  exists (select 1 from pg_constraint
           where conname = 'appointments_no_double_booking' and contype = 'x'),
  'appointments have the double-booking exclusion constraint'
);

select ok(
  exists (select 1 from pg_trigger where tgname = 'on_auth_user_created' and not tgisinternal),
  'profiles are created by trigger on signup'
);

select * from finish();
rollback;
