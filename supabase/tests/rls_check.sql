-- RLS and quota checks against the real schema, without Docker:
--   npx supabase db query --remote --yes -f supabase/tests/rls_check.sql
-- One DO block: it always ends by raising an error, so everything it did
-- (two test users, their rows) is rolled back. Success reads
-- "RLS CHECK PASSED (n checks)"; a failure names the check that broke.
do $$
declare
  a constant uuid := '00000000-0000-4000-a000-00000000000a';
  b constant uuid := '00000000-0000-4000-a000-00000000000b';
  b_note constant uuid := '00000000-0000-4000-b000-000000000001';
  a_note constant uuid := '00000000-0000-4000-b000-000000000002';
  c constant uuid := '00000000-0000-4000-a000-00000000000c';
  p constant uuid := '00000000-0000-4000-c000-000000000001';
  p_note constant uuid := '00000000-0000-4000-b000-000000000003';
  n int;
  checks int := 0;
  blocked boolean;
begin
  insert into auth.users (id, email, aud, role) values
    (a, 'rls-a@test.invalid', 'authenticated', 'authenticated'),
    (b, 'rls-b@test.invalid', 'authenticated', 'authenticated'),
    (c, 'rls-c@test.invalid', 'authenticated', 'authenticated');

  -- B writes a note.
  perform set_config('request.jwt.claims',
    json_build_object('sub', b, 'role', 'authenticated')::text, true);
  set local role authenticated;
  insert into public.notes (id, title, created_at, updated_at)
    values (b_note, 'B private', now(), now());

  -- A from here on.
  perform set_config('request.jwt.claims',
    json_build_object('sub', a, 'role', 'authenticated')::text, true);
  insert into public.notes (id, title, created_at, updated_at)
    values (a_note, 'A own', now(), now());

  select count(*) into n from public.notes;
  if n <> 1 then raise exception 'FAILED: A sees % notes, expected 1', n; end if;
  checks := checks + 1;

  if (select user_id from public.notes where id = a_note) <> a then
    raise exception 'FAILED: a new row does not belong to the signed-in user';
  end if;
  checks := checks + 1;

  if exists (select 1 from public.notes where id = b_note) then
    raise exception 'FAILED: A can read B''s note';
  end if;
  checks := checks + 1;

  blocked := false;
  begin
    insert into public.notes (id, title, created_at, updated_at, user_id)
      values (gen_random_uuid(), 'x', now(), now(), b);
  exception when insufficient_privilege then blocked := true;
  end;
  if not blocked then raise exception 'FAILED: A can write a row owned by B'; end if;
  checks := checks + 1;

  update public.notes set title = 'hacked' where id = b_note;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'FAILED: A can update B''s note'; end if;
  checks := checks + 1;

  delete from public.notes where id = b_note;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'FAILED: A can delete B''s note'; end if;
  checks := checks + 1;

  blocked := false;
  begin
    update public.notes set user_id = b where id = a_note;
  exception when insufficient_privilege then blocked := true;
  end;
  if not blocked then raise exception 'FAILED: A can hand a row to B'; end if;
  checks := checks + 1;

  blocked := false;
  begin
    perform 1 from public.user_usage;
  exception when insufficient_privilege then blocked := true;
  end;
  if not blocked then raise exception 'FAILED: quota counters are readable'; end if;
  checks := checks + 1;

  if exists (
    select 1 from storage.objects
    where bucket_id = 'covers' and name like b::text || '/%'
  ) then
    raise exception 'FAILED: A can list B''s covers';
  end if;
  checks := checks + 1;

  -- Back to the server role.
  reset role;
  if (select title from public.notes where id = b_note) <> 'B private' then
    raise exception 'FAILED: B''s note changed';
  end if;
  checks := checks + 1;

  if (select row_count from public.user_usage where user_id = a) <> 1 then
    raise exception 'FAILED: the quota counter does not count A''s rows';
  end if;
  checks := checks + 1;

  -- Shared projects: A owns one, B edits, C reads.
  perform set_config('request.jwt.claims',
    json_build_object('sub', a, 'role', 'authenticated')::text, true);
  set local role authenticated;
  perform public.create_project(p, 'Project',
    encode(extensions.digest('RLSREAD', 'sha256'), 'hex'),
    encode(extensions.digest('RLSEDIT', 'sha256'), 'hex'), 'A');
  insert into public.notes (id, title, created_at, updated_at, project_id)
    values (p_note, 'Shared', now(), now(), p);

  perform set_config('request.jwt.claims',
    json_build_object('sub', c, 'role', 'authenticated')::text, true);
  if exists (select 1 from public.notes) then
    raise exception 'FAILED: an outsider can read a project''s notes';
  end if;
  checks := checks + 1;

  blocked := false;
  begin
    perform public.rotate_project_code(p, 'editor', repeat('0', 64));
  exception when others then blocked := true;
  end;
  if not blocked then raise exception 'FAILED: an outsider can renew codes'; end if;
  checks := checks + 1;

  perform public.join_project('RLSREAD', 'C');
  select count(*) into n from public.notes;
  if n <> 1 then raise exception 'FAILED: a reader sees % notes', n; end if;
  checks := checks + 1;

  update public.notes set title = 'reader' where id = p_note;
  get diagnostics n = row_count;
  if n <> 0 then raise exception 'FAILED: a reader can edit'; end if;
  checks := checks + 1;

  perform set_config('request.jwt.claims',
    json_build_object('sub', b, 'role', 'authenticated')::text, true);
  perform public.join_project('RLSEDIT', 'B');
  update public.notes set title = 'edited' where id = p_note;
  get diagnostics n = row_count;
  if n <> 1 then raise exception 'FAILED: an editor cannot edit'; end if;
  checks := checks + 1;

  blocked := false;
  begin
    update public.notes set project_id = null, user_id = b where id = p_note;
  exception when others then blocked := true;
  end;
  if not blocked and exists (
    select 1 from public.notes where id = p_note and project_id is null
  ) then
    raise exception 'FAILED: an editor can take a record out of the project';
  end if;
  checks := checks + 1;

  blocked := false;
  begin
    perform 1 from public.project_code_hashes;
  exception when insufficient_privilege then blocked := true;
  end;
  if not blocked then raise exception 'FAILED: code hashes are readable'; end if;
  checks := checks + 1;

  -- An account with shared records can be deleted; the project keeps them.
  perform public.delete_account();
  reset role;
  if (select user_id from public.notes where id = p_note) <> a then
    raise exception 'FAILED: the project lost a record with its editor';
  end if;
  checks := checks + 1;

  -- Anonymous visitors.
  set local role anon;
  blocked := false;
  begin
    perform 1 from public.notes;
  exception when insufficient_privilege then blocked := true;
  end;
  reset role;
  if not blocked then raise exception 'FAILED: anon can read notes'; end if;
  checks := checks + 1;

  -- Always roll back.
  raise exception 'RLS CHECK PASSED (% checks)', checks;
end;
$$;
