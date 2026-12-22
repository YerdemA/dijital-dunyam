-- Shared projects: fixes on top of 20261218150000_projects.sql.
--
-- 1. `rotate_project_code` let non-members through: for them `project_role`
--    is NULL and `NULL <> 'owner'` is not true. Anonymous visitors could
--    call it too.
-- 2. A project row keeps its author and its project. Editors could write
--    rows in another user's name, or move a shared row into their own
--    personal space.
-- 3. Deleting an account failed as soon as it had project rows (the change
--    log pointed at the user / project being deleted). An editor's rows now
--    go to the project's owner; an owner's projects are deleted with
--    everything in them.
-- 4. The change log: a soft delete reads "deleted", uploads that change
--    nothing are not logged.
-- 5. Entering the read-only code no longer demotes an editor.
-- 6. Pictures an editor adds to someone else's record are readable by the
--    project's members.

-- 1 + 5. Codes and roles ---------------------------------------------------

create or replace function public.rotate_project_code(
  p_project_id uuid,
  p_role text,
  p_code_hash text
)
returns void
language plpgsql security definer
set search_path = ''
as $$
begin
  if public.project_role(p_project_id) is distinct from 'owner' then
    raise exception 'Only the owner can rotate project codes'
      using errcode = '42501';
  end if;
  if p_role = 'reader' then
    update public.project_code_hashes set read_code_hash = p_code_hash
      where project_id = p_project_id;
  elsif p_role = 'editor' then
    update public.project_code_hashes set edit_code_hash = p_code_hash
      where project_id = p_project_id;
  else
    raise exception 'Invalid code role' using errcode = '22023';
  end if;
end;
$$;

create or replace function public.join_project(
  p_code text,
  p_display_name text default ''
)
returns table (id uuid, name text, role text)
language plpgsql security definer
set search_path = ''
as $$
declare
  code_hash text := encode(
    extensions.digest(upper(trim(p_code)), 'sha256'), 'hex');
  project_key uuid;
  project_name text;
  code_role text;
  member_role text;
begin
  if auth.uid() is null then
    raise exception 'Authentication required' using errcode = '42501';
  end if;
  select p.id, p.name,
      case
        when p.owner_id = auth.uid() then 'owner'
        when c.edit_code_hash = code_hash then 'editor'
        else 'reader'
      end
    into project_key, project_name, code_role
  from public.projects p
  join public.project_code_hashes c on c.project_id = p.id
  where c.read_code_hash = code_hash or c.edit_code_hash = code_hash;
  if not found then
    raise exception 'Invalid project code' using errcode = '22023';
  end if;
  insert into public.project_members as m
    (project_id, user_id, role, display_name)
  values
    (project_key, auth.uid(), code_role, left(trim(p_display_name), 60))
  on conflict (project_id, user_id) do update
    set role = case
        when m.role = 'reader' then excluded.role
        else m.role
      end,
      display_name = coalesce(
        nullif(excluded.display_name, ''), m.display_name)
  returning m.role into member_role;
  return query select project_key, project_name, member_role;
end;
$$;

-- Hashes are for the functions above only.
revoke all on public.project_code_hashes from anon, authenticated;
revoke all on public.projects, public.project_members, public.project_activity
  from anon;

revoke all on function public.project_role(uuid) from public, anon;
revoke all on function public.create_project(uuid, text, text, text, text)
  from public, anon;
revoke all on function public.join_project(text, text) from public, anon;
revoke all on function public.rotate_project_code(uuid, text, text)
  from public, anon;
revoke all on function public.log_project_change()
  from public, anon, authenticated;

-- 2. Author and project of a row -------------------------------------------

-- Runs with the caller's rights: server-side functions (security definer,
-- e.g. `delete_account`) may still hand rows over.
create or replace function public.keep_project_row_identity()
returns trigger
language plpgsql
set search_path = ''
as $$
declare
  author uuid;
begin
  if current_user not in ('authenticated', 'anon') then return new; end if;
  if tg_op = 'UPDATE' then
    if old.project_id is not null then
      new.project_id := old.project_id;
      new.user_id := old.user_id;
    end if;
    return new;
  end if;
  -- An upsert of an existing row passes here first; its author stays.
  if new.project_id is not null then
    execute format('select user_id from public.%I where id = $1', tg_table_name)
      into author using new.id;
    new.user_id := coalesce(author, auth.uid());
  end if;
  return new;
end;
$$;

-- 3 + 4. Change log and account deletion -----------------------------------

create or replace function public.log_project_change()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
declare
  actor uuid := auth.uid();
  actor_label text;
  row_data jsonb := to_jsonb(new);
  old_data jsonb;
  fields text[] := '{}';
  action_name text := 'created';
begin
  if new.project_id is null or actor is null then return null; end if;
  if tg_op = 'UPDATE' then
    old_data := to_jsonb(old);
    select coalesce(array_agg(k order by k), '{}') into fields
    from jsonb_object_keys(row_data) k
    where old_data -> k is distinct from row_data -> k
      and k not in ('id', 'user_id', 'project_id', 'created_at', 'updated_at',
        'server_updated_at', 'search_text', 'name_key');
    if fields = '{}' then return null; end if;
    action_name := case
      when new.deleted_at is not null and old.deleted_at is null
        then 'deleted'
      else 'updated'
    end;
    fields := array_remove(fields, 'deleted_at');
  end if;
  select coalesce(m.display_name, '') into actor_label
  from public.project_members m
  where m.project_id = new.project_id and m.user_id = actor;
  if not found then return null; end if;
  insert into public.project_activity
    (project_id, actor_id, actor_name, action, component, record_id,
     record_label, changed_fields)
  values
    (new.project_id, actor, actor_label, action_name, tg_table_name, new.id,
     left(coalesce(nullif(row_data ->> 'title', ''), row_data ->> 'name', ''),
       160),
     fields);
  return null;
end;
$$;

create or replace function public.delete_account()
returns void
language plpgsql
security definer
set search_path = ''
as $$
declare
  uid uuid := auth.uid();
  t text;
begin
  if uid is null then
    raise exception 'not signed in' using errcode = '42501';
  end if;
  -- What this user added to other people's projects stays there.
  foreach t in array array[
    'reminders', 'notes', 'tags', 'note_tags', 'collections',
    'collection_items', 'events', 'people', 'routines', 'routine_logs',
    'grids', 'grid_cells', 'tasks', 'diagrams'
  ] loop
    execute format(
      'update public.%I r set user_id = p.owner_id from public.projects p '
      'where p.id = r.project_id and r.user_id = $1 and p.owner_id <> $1', t)
      using uid;
  end loop;
  delete from auth.users where id = uid;
end;
$$;

do $$
declare
  t text;
begin
  foreach t in array array[
    'reminders', 'notes', 'tags', 'note_tags', 'collections',
    'collection_items', 'events', 'people', 'routines', 'routine_logs',
    'grids', 'grid_cells', 'tasks', 'diagrams'
  ] loop
    execute format('alter table public.%I add constraint %I '
      'foreign key (project_id) references public.projects (id) '
      'on delete cascade', t, t || '_project');
    -- BEFORE triggers run by name: `*_identity` precedes `*_keep_newer`.
    execute format('create trigger %I before insert or update on public.%I '
      'for each row execute function public.keep_project_row_identity()',
      t || '_identity', t);
    -- The app deletes softly; rows only go for good with an account.
    execute format('drop trigger %I on public.%I', t || '_project_activity', t);
    execute format('create trigger %I after insert or update on public.%I '
      'for each row execute function public.log_project_change()',
      t || '_project_activity', t);
  end loop;
end;
$$;

-- 6. Pictures of project records -------------------------------------------

-- Whether the caller may read [file] of [folder]'s owner: a record of a
-- project both belong to uses it.
create or replace function public.can_read_project_file(
  folder text,
  file text
)
returns boolean
language sql stable security definer
set search_path = ''
as $$
  with shared as (
    select mine.project_id
    from public.project_members mine
    join public.project_members theirs using (project_id)
    where mine.user_id = (select auth.uid()) and theirs.user_id::text = folder
  )
  select exists (
    select 1 from public.collection_items r
    where r.project_id in (select project_id from shared)
      and r.cover_file = file
  ) or exists (
    select 1 from public.notes r
    where r.project_id in (select project_id from shared)
      and position('(image:' || file || ')' in r.body) > 0
  ) or exists (
    select 1 from public.diagrams r
    where r.project_id in (select project_id from shared)
      and position('"' || file || '"' in r.document) > 0
  )
$$;

revoke all on function public.can_read_project_file(text, text)
  from public, anon;
grant execute on function public.can_read_project_file(text, text)
  to authenticated;

drop policy "covers: own or project folder select" on storage.objects;
create policy "covers: own or project folder select" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'covers'
    and (
      (storage.foldername(name))[1] = (select auth.uid())::text
      or public.can_read_project_file(
        (storage.foldername(name))[1], storage.filename(name))
    )
  );
