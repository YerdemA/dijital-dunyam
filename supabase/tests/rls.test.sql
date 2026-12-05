-- RLS and quota checks against the real schema. Runs inside one transaction
-- that is rolled back, so it leaves nothing behind (the two users below are
-- never committed):
--   npx supabase test db --remote
begin;
create extension if not exists pgtap with schema extensions;
set local search_path = public, extensions;

select plan(12);

-- Two accounts, as the auth service would create them.
insert into auth.users (id, email, aud, role)
values
  ('00000000-0000-4000-a000-00000000000a', 'rls-a@test.invalid', 'authenticated', 'authenticated'),
  ('00000000-0000-4000-a000-00000000000b', 'rls-b@test.invalid', 'authenticated', 'authenticated');

-- B's note, written with B's identity.
set local role authenticated;
select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-4000-a000-00000000000b","role":"authenticated"}', true);
insert into public.notes (id, title, created_at, updated_at)
values ('00000000-0000-4000-b000-000000000001', 'B private', now(), now());

-- From here on: A.
select set_config('request.jwt.claims',
  '{"sub":"00000000-0000-4000-a000-00000000000a","role":"authenticated"}', true);
insert into public.notes (id, title, created_at, updated_at)
values ('00000000-0000-4000-b000-000000000002', 'A own', now(), now());

select is(
  (select count(*) from public.notes)::int, 1,
  'A sees only their own notes'
);
select is(
  (select user_id from public.notes)::text,
  '00000000-0000-4000-a000-00000000000a',
  'a new row belongs to the signed-in user'
);
select is_empty(
  $$ select 1 from public.notes where id = '00000000-0000-4000-b000-000000000001' $$,
  'A cannot read B''s note by id'
);
select throws_ok(
  $$ insert into public.notes (id, title, created_at, updated_at, user_id)
     values ('00000000-0000-4000-b000-000000000003', 'x', now(), now(),
             '00000000-0000-4000-a000-00000000000b') $$,
  '42501', null,
  'A cannot write a row owned by B'
);
select is_empty(
  $$ update public.notes set title = 'hacked'
     where id = '00000000-0000-4000-b000-000000000001' returning id $$,
  'A cannot update B''s note'
);
select is_empty(
  $$ delete from public.notes
     where id = '00000000-0000-4000-b000-000000000001' returning id $$,
  'A cannot delete B''s note'
);
select throws_ok(
  $$ update public.notes set user_id = '00000000-0000-4000-a000-00000000000b'
     where id = '00000000-0000-4000-b000-000000000002' $$,
  '42501', null,
  'A cannot hand their row to B'
);
select throws_ok(
  $$ select * from public.user_usage $$,
  '42501', null,
  'the quota counters are not readable'
);
select is_empty(
  $$ select 1 from storage.objects
     where bucket_id = 'covers'
       and name like '00000000-0000-4000-a000-00000000000b/%' $$,
  'A cannot list B''s covers'
);

-- As the server again: B's note is untouched, counters followed the inserts.
reset role;
select is(
  (select title from public.notes where id = '00000000-0000-4000-b000-000000000001'),
  'B private',
  'B''s note is unchanged'
);
select is(
  (select row_count from public.user_usage
   where user_id = '00000000-0000-4000-a000-00000000000a')::int,
  1,
  'the quota counter counts A''s rows'
);

-- Anonymous visitors see nothing.
set local role anon;
select throws_ok(
  $$ select * from public.notes $$,
  '42501', null,
  'anon cannot read notes'
);

select * from finish();
rollback;
