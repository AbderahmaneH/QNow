-- Demo data: three businesses in Algiers with live queues, and three customers.
-- Optional on a hosted project (paste it into the SQL editor once). Every demo
-- account uses the password  qnow-demo-2026  -- change or delete them before
-- real users arrive.
--
--   owner.pharmacie@qnow.test  Pharmacie El Amel (Bab Ezzouar)
--   owner.poste@qnow.test      Bureau de poste (Alger Centre)
--   owner.barber@qnow.test     Barber Shop (Hydra)
--   yacine@qnow.test, sara@qnow.test, amine@qnow.test   customers

do $$
declare
  u record;
begin
  for u in
    select * from (values
      ('a0000000-0000-4000-8000-000000000001'::uuid, 'owner.pharmacie@qnow.test',
       '{"role":"business","full_name":"Nadia Amel","phone":"0550112233","locale":"fr","business_name":"Pharmacie El Amel","category":"pharmacy","address":"Rue des Frères Bouadou","area":"Bab Ezzouar","city":"Alger","wilaya":"Alger","latitude":36.7213,"longitude":3.1847}'::jsonb),
      ('a0000000-0000-4000-8000-000000000002'::uuid, 'owner.poste@qnow.test',
       '{"role":"business","full_name":"Karim Hadj","phone":"0661223344","locale":"fr","business_name":"Bureau de poste","category":"post_office","address":"Boulevard Ben M''hidi","area":"Alger Centre","city":"Alger","wilaya":"Alger","latitude":36.7731,"longitude":3.0588}'::jsonb),
      ('a0000000-0000-4000-8000-000000000003'::uuid, 'owner.barber@qnow.test',
       '{"role":"business","full_name":"Rafik Saidi","phone":"0770334455","locale":"ar","business_name":"Barber Shop","category":"barber","address":"Rue Mohamed Gacem","area":"Hydra","city":"Alger","wilaya":"Alger","latitude":36.7406,"longitude":3.0254}'::jsonb),
      ('c0000000-0000-4000-8000-000000000001'::uuid, 'yacine@qnow.test',
       '{"role":"customer","full_name":"Yacine Benali","phone":"0555000001","locale":"en"}'::jsonb),
      ('c0000000-0000-4000-8000-000000000002'::uuid, 'sara@qnow.test',
       '{"role":"customer","full_name":"Sara Mansouri","phone":"0555000002","locale":"fr"}'::jsonb),
      ('c0000000-0000-4000-8000-000000000003'::uuid, 'amine@qnow.test',
       '{"role":"customer","full_name":"Amine Kaci","phone":"0555000003","locale":"ar"}'::jsonb)
    ) as t(id, email, meta)
  loop
    insert into auth.users (instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
                            raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
                            confirmation_token, recovery_token, email_change_token_new, email_change)
    values ('00000000-0000-0000-0000-000000000000', u.id, 'authenticated', 'authenticated', u.email,
            extensions.crypt('qnow-demo-2026', extensions.gen_salt('bf')), now(),
            '{"provider":"email","providers":["email"]}', u.meta, now(), now(), '', '', '', '')
    on conflict (id) do nothing;

    insert into auth.identities (provider_id, user_id, identity_data, provider, created_at, updated_at, last_sign_in_at)
    values (u.id::text, u.id, jsonb_build_object('sub', u.id::text, 'email', u.email, 'email_verified', true),
            'email', now(), now(), now())
    on conflict (provider_id, provider) do nothing;
  end loop;
end $$;

insert into public.queues (id, business_id, name, description, max_size, avg_service_minutes)
select v.id, b.id, v.name, v.description, v.max_size, v.minutes
  from (values
    ('b0000000-0000-4000-8000-000000000001'::uuid, 'a0000000-0000-4000-8000-000000000001'::uuid, 'Counter queue', 'Prescriptions and over-the-counter', 40, 4),
    ('b0000000-0000-4000-8000-000000000002'::uuid, 'a0000000-0000-4000-8000-000000000002'::uuid, 'Mail & parcels', 'Sending and collecting parcels', 80, 6),
    ('b0000000-0000-4000-8000-000000000003'::uuid, 'a0000000-0000-4000-8000-000000000002'::uuid, 'CCP withdrawals', 'Cash withdrawals and transfers', 80, 5),
    ('b0000000-0000-4000-8000-000000000004'::uuid, 'a0000000-0000-4000-8000-000000000003'::uuid, 'Haircuts', 'Cut, beard and styling', 15, 20)
  ) as v(id, owner_id, name, description, max_size, minutes)
  join public.businesses b on b.owner_id = v.owner_id
on conflict (id) do nothing;

-- People in line, joined through the real RPCs (as each user).
do $$
declare
  c record;
begin
  if exists (select 1 from public.queue_entries where queue_id = 'b0000000-0000-4000-8000-000000000001') then
    return;  -- already seeded
  end if;

  for c in
    select * from (values
      ('c0000000-0000-4000-8000-000000000001'::uuid, 'b0000000-0000-4000-8000-000000000001'::uuid),
      ('c0000000-0000-4000-8000-000000000002'::uuid, 'b0000000-0000-4000-8000-000000000001'::uuid),
      ('c0000000-0000-4000-8000-000000000003'::uuid, 'b0000000-0000-4000-8000-000000000002'::uuid),
      ('c0000000-0000-4000-8000-000000000001'::uuid, 'b0000000-0000-4000-8000-000000000004'::uuid)
    ) as t(user_id, queue_id)
  loop
    perform set_config('request.jwt.claims', json_build_object('sub', c.user_id, 'role', 'authenticated')::text, true);
    perform public.join_queue(c.queue_id);
  end loop;

  -- The pharmacist adds two walk-ins and calls the first person.
  perform set_config('request.jwt.claims', '{"sub":"a0000000-0000-4000-8000-000000000001","role":"authenticated"}', true);
  perform public.add_walk_in('b0000000-0000-4000-8000-000000000001', 'Walk-in · Omar', null);
  perform public.add_walk_in('b0000000-0000-4000-8000-000000000001', 'Amina K.', '0661000004');
  perform public.call_next('b0000000-0000-4000-8000-000000000001');

  perform set_config('request.jwt.claims', '', true);
end $$;
