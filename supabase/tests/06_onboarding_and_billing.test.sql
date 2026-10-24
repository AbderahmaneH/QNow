-- Onboarding (create_business, invitations) and plan limits.
begin;
create extension if not exists pgtap with schema extensions;
select plan(21);

insert into auth.users (id, email, aud, role, email_confirmed_at, raw_user_meta_data) values
  ('a1111111-1111-4111-8111-111111111111', 'newowner@test.local', 'authenticated', 'authenticated', now(),
   '{"full_name":"Nadia Kerroum","language":"fr"}'),
  ('b2222222-2222-4222-8222-222222222222', 'invitee@test.local', 'authenticated', 'authenticated', now(), '{}'),
  ('c3333333-3333-4333-8333-333333333333', 'unconfirmed@test.local', 'authenticated', 'authenticated', null, '{}');

select is((select full_name || '/' || language from public.profiles where id = 'a1111111-1111-4111-8111-111111111111'),
  'Nadia Kerroum/fr', 'signing up creates a profile from the signup metadata');

select set_config('request.jwt.claims', '{"sub":"a1111111-1111-4111-8111-111111111111","role":"authenticated"}', true);
set local role authenticated;

select set_config('test.biz', (public.create_business(
  p_name => 'Coiffure Élégance', p_business_type => 'barber', p_timezone => 'Africa/Algiers',
  p_currency => 'dzd', p_country_code => 'dz', p_language => 'fr')).id::text, true);

select is((select slug from public.businesses where id = current_setting('test.biz')::uuid), 'coiffure-elegance',
  'the booking link slug is generated from the name');
select is((select currency || '/' || country_code from public.businesses where id = current_setting('test.biz')::uuid),
  'DZD/DZ', 'currency and country are normalised to upper case');
select is((select role::text from public.memberships where business_id = current_setting('test.biz')::uuid), 'owner',
  'the creator becomes the owner');
select is((select display_name from public.staff where business_id = current_setting('test.biz')::uuid
            and user_id = 'a1111111-1111-4111-8111-111111111111'),
  'Nadia Kerroum', 'the owner is also bookable staff, named from their profile');
select results_eq(
  $$ select name from public.services where business_id = current_setting('test.biz')::uuid order by sort_order $$,
  $$ values ('Coupe'), ('Taille de barbe'), ('Coupe et barbe'), ('Coupe enfant') $$,
  'barber preset services are created in the chosen language');
select is((select count(*)::int from public.staff_services where business_id = current_setting('test.biz')::uuid), 4,
  'the owner can perform every preset service');
select results_eq(
  $$ select weekday::int from public.business_hours where business_id = current_setting('test.biz')::uuid order by 1 $$,
  $$ values (0), (1), (2), (3), (4), (6) $$,
  'default hours for Algeria are Saturday to Thursday');
select ok((select status = 'trialing' and plan_id = 'trial'
                  and trial_ends_at between now() + interval '13 days' and now() + interval '15 days'
             from public.subscriptions where business_id = current_setting('test.biz')::uuid),
  'a new business starts a 14-day trial');

select is((public.create_business(p_name => 'Coiffure Élégance', p_business_type => 'barber',
            p_timezone => 'Africa/Algiers', p_currency => 'DZD', p_country_code => 'DZ')).slug ~ '^coiffure-elegance-[0-9a-f]{4}$',
  true, 'a taken slug gets a short random suffix');
select is((public.create_business(p_name => 'صالون الأناقة', p_business_type => 'salon',
            p_timezone => 'Africa/Algiers', p_currency => 'DZD', p_country_code => 'DZ', p_language => 'ar')).slug ~ '^book(-[0-9a-f]{4})?$',
  true, 'a name without Latin letters still gets a valid slug');
select throws_ok(
  $$ select public.create_business(p_name => 'Bad TZ', p_business_type => 'other', p_timezone => 'Mars/Olympus',
                                   p_currency => 'DZD', p_country_code => 'DZ') $$,
  '23514', null, 'an unknown timezone is rejected');

-- Plan limits (trial: 3 active staff).
insert into public.staff (business_id, display_name) values (current_setting('test.biz')::uuid, 'Second');
insert into public.staff (business_id, display_name) values (current_setting('test.biz')::uuid, 'Third');
select throws_ok(
  $$ insert into public.staff (business_id, display_name) values (current_setting('test.biz')::uuid, 'Fourth') $$,
  'P0001', 'plan_limit_staff', 'the plan''s staff limit is enforced');

select throws_ok(
  $$ delete from public.memberships where business_id = current_setting('test.biz')::uuid
       and user_id = 'a1111111-1111-4111-8111-111111111111' $$,
  'P0001', 'last_owner', 'the last owner cannot leave the business');

insert into public.customers (business_id, full_name, phone)
values (current_setting('test.biz')::uuid, 'Client', '+213550007777');
reset role;

insert into public.plans (id, name, currency, max_appointments_per_month) values ('tiny', 'Tiny', 'DZD', 1);
update public.subscriptions set plan_id = 'tiny', status = 'active', trial_ends_at = null
 where business_id = current_setting('test.biz')::uuid;
create function pg_temp.book(p_hours int) returns uuid language sql as $$
  select (public.book_appointment(current_setting('test.biz')::uuid,
    (select id from public.services where business_id = current_setting('test.biz')::uuid order by sort_order limit 1),
    (select id from public.customers where business_id = current_setting('test.biz')::uuid limit 1),
    date_trunc('hour', now()) + make_interval(hours => p_hours))).id
$$;
grant execute on function pg_temp.book(int) to authenticated;

set local role authenticated;
select lives_ok($$ select pg_temp.book(48) $$, 'booking within the monthly allowance works');
select throws_ok($$ select pg_temp.book(50) $$, 'P0001', 'plan_limit_appointments',
  'the monthly appointment limit is enforced');
reset role;

update public.subscriptions set plan_id = 'trial', status = 'trialing', trial_ends_at = now() - interval '1 day'
 where business_id = current_setting('test.biz')::uuid;
set local role authenticated;
select throws_ok($$ select pg_temp.book(52) $$, 'P0001', 'subscription_inactive',
  'an expired trial stops new bookings');
select results_eq(
  $$ with u as (update public.subscriptions set status = 'active', trial_ends_at = null
                 where business_id = current_setting('test.biz')::uuid returning 1)
     select count(*)::int from u $$,
  $$ values (0) $$,
  'owners cannot change their own subscription (platform admins only)');

-- Invitations
insert into public.invitations (business_id, email, staff_id)
values (current_setting('test.biz')::uuid, 'invitee@test.local',
        (select id from public.staff where business_id = current_setting('test.biz')::uuid and display_name = 'Second'));
insert into public.invitations (business_id, email)
values (current_setting('test.biz')::uuid, 'unconfirmed@test.local');
reset role;

select set_config('request.jwt.claims', '{"sub":"b2222222-2222-4222-8222-222222222222","role":"authenticated"}', true);
set local role authenticated;
select is(public.accept_pending_invitations(), 1, 'an invited user joins on sign-in');
select ok(exists (select 1 from public.staff where display_name = 'Second'
                    and user_id = 'b2222222-2222-4222-8222-222222222222'),
  '... and is linked to their staff record');
reset role;

select set_config('request.jwt.claims', '{"sub":"c3333333-3333-4333-8333-333333333333","role":"authenticated"}', true);
set local role authenticated;
select is(public.accept_pending_invitations(), 0, 'an unconfirmed email cannot accept an invitation');
reset role;

select * from finish();
rollback;
