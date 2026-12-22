-- Shared projects. Access codes have 100 bits of entropy and only their
-- SHA-256 hashes are stored on the server. Anonymous Supabase Auth users are
-- used for code-based membership; no e-mail account is required.

create extension if not exists pgcrypto with schema extensions;

create table public.projects (
  id uuid primary key,
  name text not null check (length(trim(name)) between 1 and 100),
  owner_id uuid not null references auth.users (id) on delete cascade,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  server_updated_at timestamptz not null default now()
);

create table public.project_code_hashes (
  project_id uuid primary key references public.projects (id) on delete cascade,
  read_code_hash text not null unique,
  edit_code_hash text not null unique
);

create table public.project_members (
  project_id uuid not null references public.projects (id) on delete cascade,
  user_id uuid not null references auth.users (id) on delete cascade,
  role text not null check (role in ('owner', 'editor', 'reader')),
  display_name text not null default '',
  joined_at timestamptz not null default now(),
  primary key (project_id, user_id)
);

create table public.project_activity (
  id bigint generated always as identity primary key,
  project_id uuid not null references public.projects (id) on delete cascade,
  actor_id uuid references auth.users (id) on delete set null,
  actor_name text not null,
  action text not null check (action in ('created', 'updated', 'deleted')),
  component text not null,
  record_id uuid not null,
  record_label text not null default '',
  changed_fields text[] not null default '{}',
  changed_at timestamptz not null default now()
);

create index project_activity_recent
  on public.project_activity (project_id, changed_at desc);

create or replace function public.project_role(p_project_id uuid)
returns text
language sql stable security definer
set search_path = ''
as $$
  select m.role from public.project_members m
  where m.project_id = p_project_id and m.user_id = (select auth.uid())
$$;

create or replace function public.create_project(
  p_id uuid,
  p_name text,
  p_read_hash text,
  p_edit_hash text,
  p_display_name text default ''
)
returns table (id uuid, name text, role text)
language plpgsql security definer
set search_path = ''
as $$
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  if p_read_hash = p_edit_hash then raise exception 'Codes must be different'; end if;
  insert into public.projects (id, name, owner_id)
  values (p_id, trim(p_name), auth.uid());
  insert into public.project_code_hashes (project_id, read_code_hash, edit_code_hash)
  values (p_id, p_read_hash, p_edit_hash);
  insert into public.project_members (project_id, user_id, role, display_name)
  values (p_id, auth.uid(), 'owner', left(trim(p_display_name), 60));
  return query select p_id, trim(p_name), 'owner'::text;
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
  project_key uuid;
  project_name text;
  project_owner uuid;
  reader_hash text;
  editor_hash text;
  member_role text;
begin
  if auth.uid() is null then raise exception 'Authentication required'; end if;
  select p.id, p.name, p.owner_id, c.read_code_hash, c.edit_code_hash
    into project_key, project_name, project_owner, reader_hash, editor_hash
  from public.projects p
  join public.project_code_hashes c on c.project_id = p.id
  where c.read_code_hash = encode(extensions.digest(upper(trim(p_code)), 'sha256'), 'hex')
     or c.edit_code_hash = encode(extensions.digest(upper(trim(p_code)), 'sha256'), 'hex')
  limit 1;
  if not found then raise exception 'Invalid project code' using errcode = '22023'; end if;
  member_role := case
    when project_owner = auth.uid() then 'owner'
    when editor_hash = encode(extensions.digest(upper(trim(p_code)), 'sha256'), 'hex')
      then 'editor'
    else 'reader'
  end;
  insert into public.project_members (project_id, user_id, role, display_name)
  values (project_key, auth.uid(), member_role, left(trim(p_display_name), 60))
  on conflict (project_id, user_id) do update
    set role = case
      when public.project_members.role = 'owner' then 'owner'
      else excluded.role
    end,
    display_name = excluded.display_name;
  return query select project_key, project_name, member_role;
end;
$$;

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
  if public.project_role(p_project_id) <> 'owner' then
    raise exception 'Only the owner can rotate project codes' using errcode = '42501';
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

alter table public.projects enable row level security;
alter table public.project_code_hashes enable row level security;
alter table public.project_members enable row level security;
alter table public.project_activity enable row level security;

grant select on public.projects, public.project_members, public.project_activity
  to authenticated;
revoke insert, update, delete on public.projects, public.project_members,
  public.project_activity from anon, authenticated;

create policy "members can view project" on public.projects
  for select to authenticated using (public.project_role(id) is not null);
create policy "members can view memberships" on public.project_members
  for select to authenticated
  using (user_id = (select auth.uid()) or public.project_role(project_id) is not null);
create policy "members can view project activity" on public.project_activity
  for select to authenticated using (public.project_role(project_id) is not null);

grant execute on function public.project_role(uuid) to authenticated;
grant execute on function public.create_project(uuid, text, text, text, text)
  to authenticated;
grant execute on function public.join_project(text, text) to authenticated;
grant execute on function public.rotate_project_code(uuid, text, text)
  to authenticated;

-- Every existing synced component can belong to one project. Personal rows
-- retain project_id = NULL.
do $$
declare
  t text;
begin
  foreach t in array array[
    'reminders', 'notes', 'tags', 'note_tags', 'collections',
    'collection_items', 'events', 'people', 'routines', 'routine_logs',
    'grids', 'grid_cells', 'tasks', 'diagrams'
  ] loop
    execute format('alter table public.%I add column project_id uuid', t);
    execute format('create index %I on public.%I (project_id, server_updated_at)',
      t || '_project_changes', t);
    execute format('drop policy "own rows: select" on public.%I', t);
    execute format('drop policy "own rows: insert" on public.%I', t);
    execute format('drop policy "own rows: update" on public.%I', t);
    execute format('drop policy "own rows: delete" on public.%I', t);
    execute format($p$
      create policy "project rows: select" on public.%1$I
        for select to authenticated
        using (user_id = (select auth.uid()) or
          public.project_role(project_id) is not null);
      create policy "project rows: insert" on public.%1$I
        for insert to authenticated
        with check ((project_id is null and user_id = (select auth.uid()))
          or public.project_role(project_id) in ('owner', 'editor'));
      create policy "project rows: update" on public.%1$I
        for update to authenticated
        using ((project_id is null and user_id = (select auth.uid())) or
          public.project_role(project_id) in ('owner', 'editor'))
        with check ((project_id is null and user_id = (select auth.uid())) or
          public.project_role(project_id) in ('owner', 'editor'));
      create policy "project rows: delete" on public.%1$I
        for delete to authenticated
        using ((project_id is null and user_id = (select auth.uid())) or
          public.project_role(project_id) in ('owner', 'editor'));
    $p$, t);
  end loop;
end;
$$;

-- A project member can read image files referenced by that project's rows,
-- while uploads and deletes remain restricted to the uploader's own folder.
drop policy "covers: own folder select" on storage.objects;
create policy "covers: own or project folder select" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'covers'
    and (
      (storage.foldername(name))[1] = (select auth.uid())::text
      or exists (
        select 1 from public.collection_items ci
        where ci.user_id = ((storage.foldername(name))[1])::uuid
          and ci.cover_file = storage.filename(name)
          and public.project_role(ci.project_id) is not null
      )
      or exists (
        select 1 from public.notes n
        where n.user_id = ((storage.foldername(name))[1])::uuid
          and position('image:' || storage.filename(name) || ')' in n.body) > 0
          and public.project_role(n.project_id) is not null
      )
      or exists (
        select 1 from public.diagrams d
        where d.user_id = ((storage.foldername(name))[1])::uuid
          and position(storage.filename(name) in d.document) > 0
          and public.project_role(d.project_id) is not null
      )
    )
  );

create or replace function public.log_project_change()
returns trigger
language plpgsql security definer
set search_path = ''
as $$
declare
  row_data jsonb;
  old_data jsonb;
  project_key uuid;
  row_key uuid;
  label text;
  fields text[] := '{}';
  action_name text;
  actor text;
begin
  if tg_op = 'DELETE' then
    row_data := to_jsonb(old);
    project_key := old.project_id;
    row_key := old.id;
    action_name := 'deleted';
  else
    row_data := to_jsonb(new);
    project_key := new.project_id;
    row_key := new.id;
    action_name := case when tg_op = 'INSERT' then 'created' else 'updated' end;
    if tg_op = 'UPDATE' then
      old_data := to_jsonb(old);
      select coalesce(array_agg(k), '{}') into fields
      from jsonb_each(row_data) e(k, v)
      where old_data -> k is distinct from v
        and k not in ('updated_at', 'server_updated_at', 'is_dirty');
    end if;
  end if;
  if project_key is null then
    if tg_op = 'DELETE' then return old; end if;
    return new;
  end if;
  select coalesce(nullif(m.display_name, ''), 'Katılımcı') into actor
  from public.project_members m
  where m.project_id = project_key and m.user_id = (select auth.uid());
  label := coalesce(nullif(row_data ->> 'title', ''),
    nullif(row_data ->> 'name', ''), nullif(row_data ->> 'label', ''), '');
  insert into public.project_activity
    (project_id, actor_id, actor_name, action, component, record_id,
     record_label, changed_fields)
  values
    (project_key, (select auth.uid()), coalesce(actor, ''), action_name,
     tg_table_name, row_key, left(label, 160), fields);
  if tg_op = 'DELETE' then return old; end if;
  return new;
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
    execute format('create trigger %I after insert or update or delete on public.%I '
      'for each row execute function public.log_project_change()',
      t || '_project_activity', t);
  end loop;
end;
$$;
