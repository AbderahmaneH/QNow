-- Reminder scheduling, dispatch claiming, retries, delivery receipts, quotas.
begin;
create extension if not exists pgtap with schema extensions;
select plan(21);

insert into auth.users (id, email, aud, role, email_confirmed_at) values
  ('a1111111-1111-4111-8111-111111111111', 'owner@test.local', 'authenticated', 'authenticated', now());

select set_config('request.jwt.claims', '{"sub":"a1111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
select public.create_business(
  p_name => 'Reminder Test', p_business_type => 'salon', p_timezone => 'Africa/Algiers',
  p_currency => 'DZD', p_country_code => 'DZ', p_slug => 'rem-test',
  p_hours => (select jsonb_agg(jsonb_build_object('weekday', d, 'opens_at', '00:00', 'closes_at', '23:59'))
                from generate_series(0, 6) d));
select set_config('request.jwt.claims', '', true);

-- Keep the dispatcher's queue to this test's rows only.
update public.reminders set status = 'cancelled' where status in ('queued', 'sending');

do $$
declare
  v_biz uuid := (select id from public.businesses where slug = 'rem-test');
begin
  insert into public.customers (business_id, full_name, phone, reminder_channel) values
    (v_biz, 'SMS customer', '+213550006661', 'sms'),
    (v_biz, 'Quiet customer', '+213550006662', 'none');
  perform set_config('test.biz', v_biz::text, true);
  perform set_config('test.service', (select id::text from public.services where business_id = v_biz and sort_order = 1), true);
  perform set_config('test.sms', (select id::text from public.customers where business_id = v_biz and reminder_channel = 'sms'), true);
  perform set_config('test.quiet', (select id::text from public.customers where business_id = v_biz and reminder_channel = 'none'), true);
end;
$$;

create function pg_temp.book(p_customer text, p_start timestamptz) returns uuid language sql as $$
  select (public.book_appointment(current_setting('test.biz')::uuid, current_setting('test.service')::uuid,
                                  current_setting(p_customer)::uuid, p_start)).id
$$;
create function pg_temp.msgs(p_appt uuid, p_status text default 'queued')
returns table (kind text, offset_minutes int, scheduled_for timestamptz)
language sql as $$
  select kind::text, offset_minutes, scheduled_for from public.reminders
   where appointment_id = p_appt and status::text = p_status order by scheduled_for, kind
$$;
grant execute on function pg_temp.book(text, timestamptz), pg_temp.msgs(uuid, text) to authenticated;

select set_config('request.jwt.claims', '{"sub":"a1111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
set local role authenticated;
select set_config('test.start', date_trunc('hour', now() + interval '3 days')::text, true);
select set_config('test.appt', pg_temp.book('test.sms', current_setting('test.start')::timestamptz)::text, true);
reset role;

-- Scheduling
select results_eq(
  $$ select kind, offset_minutes, scheduled_for from pg_temp.msgs(current_setting('test.appt')::uuid) $$,
  format($$ values ('booking_confirmed', null::int, %L::timestamptz),
                   ('reminder', 1440, %L::timestamptz - interval '24 hours'),
                   ('reminder', 120, %L::timestamptz - interval '2 hours') $$,
         now(), current_setting('test.start'), current_setting('test.start')),
  'booking queues a confirmation now plus reminders 24 h and 2 h before');

set local role authenticated;
select set_config('test.soon', pg_temp.book('test.sms', date_trunc('hour', now() + interval '4 hours'))::text, true);
select set_config('test.quiet_appt', pg_temp.book('test.quiet', date_trunc('hour', now() + interval '5 days'))::text, true);
reset role;
select results_eq(
  $$ select kind, offset_minutes from pg_temp.msgs(current_setting('test.soon')::uuid) $$,
  $$ values ('booking_confirmed', null::int), ('reminder', 120) $$,
  'a reminder whose time has already passed is skipped');
select is_empty($$ select * from pg_temp.msgs(current_setting('test.quiet_appt')::uuid) $$,
  'customers who chose no reminders get no messages');

-- Reschedule: old reminders cancelled, new ones queued at the new times.
set local role authenticated;
select public.reschedule_appointment(current_setting('test.appt')::uuid,
                                     current_setting('test.start')::timestamptz + interval '1 day');
reset role;
select is((select count(*)::int from pg_temp.msgs(current_setting('test.appt')::uuid, 'cancelled')), 2,
  'rescheduling cancels the two pending reminders');
select results_eq(
  $$ select kind, scheduled_for from pg_temp.msgs(current_setting('test.appt')::uuid) where kind <> 'booking_confirmed' $$,
  format($$ values ('rescheduled', now()),
                   ('reminder', %L::timestamptz + interval '1 day' - interval '24 hours'),
                   ('reminder', %L::timestamptz + interval '1 day' - interval '2 hours') $$,
         current_setting('test.start'), current_setting('test.start')),
  '... queues reminders for the new time and a "rescheduled" message');

-- Business cancels: pending reminders cancelled, the customer is told.
set local role authenticated;
update public.appointments set status = 'cancelled' where id = current_setting('test.soon')::uuid;
reset role;
select results_eq(
  $$ select kind from pg_temp.msgs(current_setting('test.soon')::uuid) $$,
  $$ values ('booking_confirmed'), ('cancelled') $$,
  'cancelling by the business notifies the customer and drops the reminder');

-- Reminders disabled for the business: confirmations still go out.
update public.businesses set reminders_enabled = false where id = current_setting('test.biz')::uuid;
set local role authenticated;
select set_config('test.noremind', pg_temp.book('test.sms', date_trunc('hour', now() + interval '6 days'))::text, true);
reset role;
select results_eq($$ select kind from pg_temp.msgs(current_setting('test.noremind')::uuid) $$,
  $$ values ('booking_confirmed') $$, 'with reminders off only the confirmation is queued');
update public.businesses set reminders_enabled = true where id = current_setting('test.biz')::uuid;

-- -----------------------------------------------------------------------------
-- Dispatch
-- -----------------------------------------------------------------------------
set local role service_role;
create temp table claimed as select * from public.claim_due_reminders(100) as c (msg);
reset role;

select is((select count(*)::int from claimed), 5,
  'claiming picks up every message that is due now (confirmations, rescheduled, cancelled), nothing in the future');
select ok((select bool_and((msg ->> 'attempt')::int = 1 and msg ->> 'language' is not null
                           and msg -> 'customer' ->> 'phone' is not null) from claimed),
  'claimed messages carry everything needed to render and send them');
select is((select count(*)::int from public.reminders r join claimed c on (c.msg ->> 'id')::uuid = r.id
            where r.status = 'sending'), 5, 'claimed messages are marked as sending');
set local role service_role;
select is_empty($$ select * from public.claim_due_reminders(100) $$,
  'a second worker cannot claim the same messages');

create temp table first_msg as select (msg ->> 'id')::uuid as id from claimed limit 1;
select is(public.complete_reminder((select id from first_msg), false, 'twilio', null, 'timeout', true)::text,
  'queued', 'a retryable failure goes back to the queue');
reset role;
select ok((select next_attempt_at > now() and attempts = 1 and last_error = 'timeout'
             from public.reminders where id = (select id from first_msg)),
  '... with a backoff delay and the error recorded');
select is((select count(*)::int from public.reminder_attempts where reminder_id = (select id from first_msg)), 1,
  'every attempt is logged');

update public.reminders set status = 'sending', max_attempts = 1 where id = (select id from first_msg);
set local role service_role;
select is(public.complete_reminder((select id from first_msg), false, 'twilio', null, 'invalid number', true)::text,
  'failed', 'after the last attempt the message is marked failed');

create temp table second_msg as select (msg ->> 'id')::uuid as id from claimed offset 1 limit 1;
select is(public.complete_reminder((select id from second_msg), true, 'twilio', 'SM123')::text,
  'sent', 'a successful send is marked sent');
select is(public.record_delivery_status('twilio', 'SM123', 'delivered'), 1,
  'a delivery receipt is matched by provider message id');
reset role;
select is((select status::text from public.reminders where id = (select id from second_msg)), 'delivered',
  '... and marks the message delivered');

-- Staff push: an online booking notifies owners who have the app installed.
set local role authenticated;
select public.register_device('fcm-token-0123456789abcdef', 'android');
reset role;
set local role service_role;
select public.public_create_booking('rem-test', current_setting('test.service')::uuid,
  (select start_at from public.public_get_slots('rem-test', current_setting('test.service')::uuid,
                                                (now() at time zone 'Africa/Algiers')::date + 2,
                                                (now() at time zone 'Africa/Algiers')::date + 2) limit 1),
  'Online customer', '+213550006663', null, 'sms');
reset role;
select is((select count(*)::int from public.reminders
            where business_id = current_setting('test.biz')::uuid and kind = 'staff_new_booking'
              and channel = 'push' and recipient_user_id = 'a1111111-1111-4111-8111-111111111111'),
  1, 'an online booking queues a push for the owner');

-- Message quota
insert into public.plans (id, name, currency, max_messages_per_month) values ('one_msg', 'One message', 'DZD', 1);
update public.subscriptions set plan_id = 'one_msg' where business_id = current_setting('test.biz')::uuid;
update public.usage_counters set messages_count = 0 where business_id = current_setting('test.biz')::uuid;
set local role service_role;
select ok(public.consume_message_quota(current_setting('test.biz')::uuid), 'the first message fits the plan');
select ok(not public.consume_message_quota(current_setting('test.biz')::uuid), 'the next one exceeds it');
reset role;

select * from finish();
rollback;
