-- End-to-end queue flow: sign-up, joining, privacy, calling, serving, alerts,
-- closing, deleting and account deletion.
begin;
create extension if not exists pgtap with schema extensions;
select plan(60);

-- ---------------------------------------------------------------------------
-- Accounts (the auth trigger creates profiles and businesses)
-- ---------------------------------------------------------------------------
insert into auth.users (id, email, aud, role, email_confirmed_at, raw_user_meta_data) values
  ('11111111-1111-4111-8111-111111111111', 'o1@test.local', 'authenticated', 'authenticated', now(),
   '{"role":"business","full_name":"Owner One","business_name":"Pharma One","category":"pharmacy","latitude":36.75,"longitude":3.05,"phone":"0550 11 22 33"}'),
  ('22222222-2222-4222-8222-222222222222', 'o2@test.local', 'authenticated', 'authenticated', now(),
   '{"role":"business","full_name":"Owner Two","business_name":"Shop Two","category":"not-a-category","phone":"12"}'),
  ('33333333-3333-4333-8333-333333333333', 'c1@test.local', 'authenticated', 'authenticated', now(),
   '{"role":"customer","full_name":"Cust One","locale":"en"}'),
  ('44444444-4444-4444-8444-444444444444', 'c2@test.local', 'authenticated', 'authenticated', now(),
   '{"full_name":"Cust Two","locale":"ar"}'),
  ('55555555-5555-4555-8555-555555555555', 'c3@test.local', 'authenticated', 'authenticated', now(),
   '{"role":"customer","full_name":"Cust Three","locale":"fr"}'),
  ('66666666-6666-4666-8666-666666666666', 'x@test.local', 'authenticated', 'authenticated', now(),
   '{"role":"admin","full_name":"Z"}');

select is((select role::text from public.profiles where id = '11111111-1111-4111-8111-111111111111'), 'business',
  'business sign-up creates a business profile');
select results_eq(
  $$ select name, category::text, phone, latitude from public.businesses where owner_id = '11111111-1111-4111-8111-111111111111' $$,
  $$ values ('Pharma One'::text, 'pharmacy'::text, '0550112233'::text, 36.75::double precision) $$,
  'the business row is created from the sign-up data (phone normalised)');
select results_eq(
  $$ select category::text, phone from public.businesses where owner_id = '22222222-2222-4222-8222-222222222222' $$,
  $$ values ('other'::text, null::text) $$,
  'bad category and phone fall back instead of failing the sign-up');
select is((select role::text from public.profiles where id = '44444444-4444-4444-8444-444444444444'), 'customer',
  'role defaults to customer');
select results_eq(
  $$ select role::text, full_name from public.profiles where id = '66666666-6666-4666-8666-666666666666' $$,
  $$ values ('customer'::text, 'QNow user'::text) $$,
  'an unknown role becomes customer and a too-short name gets a placeholder');

-- ---------------------------------------------------------------------------
-- Owner creates queues
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
set local role authenticated;
insert into public.queues (business_id, name, max_size, avg_service_minutes)
values (public.my_business_id(), 'Q1', 3, 4),
       (public.my_business_id(), 'Q2', 10, 5),
       (public.my_business_id(), 'Q3', 10, 5),
       (public.my_business_id(), 'Q4', 10, 5),
       (public.my_business_id(), 'Q5', 10, 5);
select is((select count(*)::int from public.queues where name like 'Q_'), 5, 'owner creates queues');
select throws_ok(
  $$ update public.queues set waiting_count = 99 where name = 'Q1' $$, '42501', null,
  'owner cannot write derived columns');
reset role;

select set_config('test.q1', (select id::text from public.queues where name = 'Q1'), true);
select set_config('test.q2', (select id::text from public.queues where name = 'Q2'), true);
select set_config('test.q3', (select id::text from public.queues where name = 'Q3'), true);
select set_config('test.q4', (select id::text from public.queues where name = 'Q4'), true);
select set_config('test.q5', (select id::text from public.queues where name = 'Q5'), true);

select set_config('request.jwt.claims', '{"sub":"22222222-2222-4222-8222-222222222222","role":"authenticated"}', true);
set local role authenticated;
select throws_ok(
  format($$ insert into public.queues (business_id, name) values ((select business_id from public.queues where id = %L), 'hijack') $$,
         current_setting('test.q1')),
  '42501', null, 'another owner cannot add a queue to my business');
select results_eq(
  $$ with u as (update public.queues set name = 'mine now' where id = current_setting('test.q1')::uuid returning 1)
     select count(*)::int from u $$,
  $$ values (0) $$,
  'another owner cannot rename my queue');
reset role;

-- ---------------------------------------------------------------------------
-- Customers join
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"33333333-3333-4333-8333-333333333333","role":"authenticated"}', true);
set local role authenticated;
select is((select ticket from public.join_queue(current_setting('test.q1')::uuid)), 1, 'first customer gets ticket 1');
select throws_ok(format('select public.join_queue(%L)', current_setting('test.q1')), 'P0001', 'already_in_queue',
  'cannot join the same queue twice');
reset role;

select set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
set local role authenticated;
select throws_ok(format('select public.join_queue(%L)', current_setting('test.q1')), 'P0001', 'customers_only',
  'business accounts cannot join queues');
reset role;

select set_config('request.jwt.claims', '{"sub":"44444444-4444-4444-8444-444444444444","role":"authenticated"}', true);
set local role authenticated;
select is((select ahead_at_join from public.join_queue(current_setting('test.q1')::uuid)), 1, 'second customer has one person ahead');
reset role;

select set_config('request.jwt.claims', '{"sub":"55555555-5555-4555-8555-555555555555","role":"authenticated"}', true);
set local role authenticated;
select is((select ticket from public.join_queue(current_setting('test.q1')::uuid)), 3, 'third customer gets ticket 3');
select results_eq(
  $$ select "position", people_ahead, est_wait_minutes, queue_name, business_name from public.my_entries() $$,
  $$ values (3, 2, 8, 'Q1'::text, 'Pharma One'::text) $$,
  'my_entries shows position, people ahead and estimate');
select is((select count(*)::int from public.queue_entries), 1, 'a customer sees only their own entry');
select throws_ok($$ update public.queue_entries set status = 'served' $$, '42501', null,
  'customers cannot change entries directly');
select throws_ok($$ delete from public.queue_entries $$, '42501', null, 'customers cannot delete entries');
select is((select waiting_count from public.queues where id = current_setting('test.q1')::uuid), 3,
  'everyone sees the live waiting count');
reset role;

select set_config('request.jwt.claims', '{"sub":"66666666-6666-4666-8666-666666666666","role":"authenticated"}', true);
set local role authenticated;
select throws_ok(format('select public.join_queue(%L)', current_setting('test.q1')), 'P0001', 'queue_full',
  'a full queue rejects new people');
reset role;

-- ---------------------------------------------------------------------------
-- Owner view and actions
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"22222222-2222-4222-8222-222222222222","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.queue_entries), 0, 'another owner sees none of my entries');
select throws_ok(
  format('select public.call_next(%L)', current_setting('test.q1')), 'P0001', 'queue_not_found',
  'another owner cannot call my customers');
reset role;

select set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
set local role authenticated;
select is((select count(*)::int from public.queue_entries where queue_id = current_setting('test.q1')::uuid), 3,
  'the owner sees the whole waiting list');
select throws_ok(format('select public.add_walk_in(%L, %L)', current_setting('test.q1'), 'Walker'), 'P0001', 'queue_full',
  'walk-ins respect capacity too');
select is((select display_name from public.call_next(current_setting('test.q1')::uuid)), 'Cust One',
  'call_next calls the first person in line');
select is((select now_serving from public.queues where id = current_setting('test.q1')::uuid), 1,
  'now serving shows the called ticket');
reset role;

select results_eq(
  $$ select kind, title, push_status from public.notifications where user_id = '33333333-3333-4333-8333-333333333333' $$,
  $$ values ('your_turn'::text, 'It''s your turn!'::text, 'skipped'::text) $$,
  'the called customer gets a "your turn" notification (push skipped: no device)');
select is((select count(*)::int from public.notifications where kind = 'almost_turn'), 0,
  'nobody moved yet, so no "almost" alerts');

select set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
set local role authenticated;
select is((select status::text from public.serve_entry(
  (select id from public.queue_entries where queue_id = current_setting('test.q1')::uuid and ticket = 1))), 'served',
  'serve marks the person served');
select throws_ok(
  format('select public.serve_entry(%L)', (select id from public.queue_entries where queue_id = current_setting('test.q1')::uuid and ticket = 1)),
  'P0001', 'entry_not_active', 'a double tap on serve is rejected');
reset role;

select is((select waiting_count from public.queues where id = current_setting('test.q1')::uuid), 2,
  'serving shrinks the line');
select is((select served_today from public.queues where id = current_setting('test.q1')::uuid), 1,
  'served today counts the serve');
select results_eq(
  $$ select title from public.notifications where user_id = '55555555-5555-4555-8555-555555555555' and kind = 'almost_turn' $$,
  $$ values ('C''est bientôt votre tour'::text) $$,
  'the customer now 1 away gets an "almost" alert in French');
select results_eq(
  $$ select title from public.notifications where user_id = '44444444-4444-4444-8444-444444444444' and kind = 'almost_turn' $$,
  $$ values ('اقترب دورك'::text) $$,
  'the customer now first in line gets it in Arabic');

-- The same customer is not alerted twice.
select set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
set local role authenticated;
select lives_ok(format('select public.add_walk_in(%L, %L, %L)', current_setting('test.q1'), 'Walk-in Omar', '0661 00 00 04'),
  'owner adds a walk-in');
select throws_ok(format('select public.add_walk_in(%L, %L, %L)', current_setting('test.q1'), 'Bad', 'abc'), 'P0001', 'invalid_phone',
  'a walk-in phone must be valid');
reset role;
select is((select count(*)::int from public.notifications where kind = 'almost_turn'), 2, 'alerts are sent once');
select results_eq(
  $$ select user_id is null, notify, phone from public.queue_entries where display_name = 'Walk-in Omar' $$,
  $$ values (true, false, '0661000004'::text) $$,
  'a walk-in has no account and no push');

-- ---------------------------------------------------------------------------
-- Customer controls
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"44444444-4444-4444-8444-444444444444","role":"authenticated"}', true);
set local role authenticated;
select lives_ok(format('select public.set_entry_notify(%L, false)', (select entry_id from public.my_entries() limit 1)),
  'a customer can mute alerts for an entry');
select lives_ok(format('select public.leave_queue(%L)', (select entry_id from public.my_entries() limit 1)),
  'a customer can leave');
select is((select count(*)::int from public.my_entries()), 0, 'after leaving, the entry is gone from my_entries');
select is((select count(*)::int from public.notifications), 1, 'a customer only sees their own notifications');
reset role;

select set_config('request.jwt.claims', '{"sub":"55555555-5555-4555-8555-555555555555","role":"authenticated"}', true);
set local role authenticated;
select throws_ok(
  format('select public.leave_queue(%L)', (select id from public.queue_entries where display_name = 'Walk-in Omar')),
  'P0001', 'entry_not_found', 'nobody can leave someone else''s entry');
select results_eq($$ select "position", people_ahead from public.my_entries() $$, $$ values (1, 0) $$,
  'positions close the gap after people leave');
select lives_ok($$ select public.register_device_token('fcm-token-for-customer-three-0001', 'android') $$,
  'a customer registers their device');
select throws_ok($$ update public.profiles set role = 'business' $$, '42501', null, 'role cannot be changed');
reset role;

-- Max three active queues
select set_config('request.jwt.claims', '{"sub":"33333333-3333-4333-8333-333333333333","role":"authenticated"}', true);
set local role authenticated;
select public.join_queue(current_setting('test.q2')::uuid);
select public.join_queue(current_setting('test.q3')::uuid);
select public.join_queue(current_setting('test.q4')::uuid);
select throws_ok(format('select public.join_queue(%L)', current_setting('test.q5')), 'P0001', 'max_active_queues',
  'a customer can be in at most three queues');
select is((select count(*)::int from public.browse_queues(36.75, 3.05, 10, null, 100) where business_name = 'Pharma One'), 5,
  'browse_queues lists nearby active queues');
select is((select count(*)::int from public.browse_queues(36.75, 3.05, 10, 'q2', 100)), 1, 'browse_queues searches');
reset role;

-- ---------------------------------------------------------------------------
-- Push needs Vault configuration: without it the row is marked skipped.
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
set local role authenticated;
select is(public.close_queue(current_setting('test.q1')::uuid), 2, 'closing a queue releases everyone in it');
select throws_ok(format('select public.serve_entry(%L)', (select id from public.queue_entries where display_name = 'Walk-in Omar')),
  'P0001', 'entry_not_active', 'released entries cannot be served');
delete from public.queues where id = current_setting('test.q2')::uuid;
reset role;

select results_eq(
  $$ select kind, push_status, push_error from public.notifications
      where user_id = '55555555-5555-4555-8555-555555555555' and kind = 'queue_closed' $$,
  $$ values ('queue_closed'::text, 'skipped'::text, 'push not configured'::text) $$,
  'with a device but no Vault secrets, push is skipped (in-app delivery still works)');
select is((select is_active from public.queues where id = current_setting('test.q1')::uuid), false,
  'a closed queue is paused');
select is((select count(*)::int from public.notifications
            where user_id = '33333333-3333-4333-8333-333333333333' and kind = 'queue_closed'), 1,
  'deleting a queue tells the people in it');

select set_config('request.jwt.claims', '{"sub":"55555555-5555-4555-8555-555555555555","role":"authenticated"}', true);
set local role authenticated;
select throws_ok(format('select public.join_queue(%L)', current_setting('test.q1')), 'P0001', 'queue_paused',
  'a paused queue cannot be joined');
reset role;

-- ---------------------------------------------------------------------------
-- Account deletion
-- ---------------------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"33333333-3333-4333-8333-333333333333","role":"authenticated"}', true);
set local role authenticated;
select lives_ok('select public.delete_my_account()', 'a customer can delete their account');
reset role;
select is((select count(*)::int from auth.users where id = '33333333-3333-4333-8333-333333333333'), 0,
  'the auth user is gone');
select is((select count(*)::int from public.queue_entries
            where user_id is null and display_name = 'Cust One' and status in ('waiting', 'called')), 0,
  'their places were released, not left as ghosts');

select set_config('request.jwt.claims', '{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
set local role authenticated;
select lives_ok('select public.delete_my_account()', 'a business can delete their account');
reset role;
select is((select count(*)::int from public.queues where name like 'Q_'), 0, 'their queues are gone');

select * from finish();
rollback;
