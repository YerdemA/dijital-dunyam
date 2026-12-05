-- Faz 12.6 + 13.2: live updates and per-account limits.
--
-- 1. Realtime: the synced tables join the `supabase_realtime` publication.
--    Clients subscribe with `user_id=eq.<own id>`; RLS still decides what a
--    subscriber may see. A change only tells the client to pull; the rows
--    themselves still come through the normal sync.
-- 2. Row quota: at most `max_rows` rows per account across all synced
--    tables (soft-deleted rows count until the app removes them for good).
--    A counter row per account (`user_usage`) is kept by triggers, so a
--    check costs one row update instead of a count. Over the limit, an
--    insert fails with SQLSTATE 53400 (the app shows "cloud space full").
--    Updates of existing rows always pass, so nothing already stored gets
--    stuck.
-- 3. Image quota: at most 3000 objects per account in `covers` (the insert
--    policy counts the account's folder; the bucket already caps each file
--    at 5 MB).

-- 1. Realtime --------------------------------------------------------------

alter publication supabase_realtime add table
  public.reminders,
  public.notes,
  public.tags,
  public.note_tags,
  public.collections,
  public.collection_items,
  public.events,
  public.people,
  public.routines,
  public.routine_logs,
  public.grids,
  public.grid_cells,
  public.tasks,
  public.diagrams;

-- 2. Row quota -------------------------------------------------------------

create table public.user_usage (
  user_id uuid primary key references auth.users (id) on delete cascade,
  row_count bigint not null default 0
);

-- Nobody reads or writes it directly; only the triggers below
-- (security definer) do.
alter table public.user_usage enable row level security;
revoke all on public.user_usage from anon, authenticated;

create function public.quota_max_rows()
returns bigint
language sql
immutable
set search_path = ''
as $$ select 100000::bigint $$;

create function public.count_user_rows()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
declare
  total bigint;
begin
  if tg_op = 'INSERT' then
    insert into public.user_usage as u (user_id, row_count)
    values (new.user_id, 1)
    on conflict (user_id) do update set row_count = u.row_count + 1
    returning u.row_count into total;
    if total > public.quota_max_rows() then
      raise exception 'row quota reached (% rows)', public.quota_max_rows()
        using errcode = '53400';
    end if;
    return new;
  end if;
  -- DELETE (account deletion cascades remove the counter row itself).
  update public.user_usage
    set row_count = greatest(row_count - 1, 0)
    where user_id = old.user_id;
  return old;
end;
$$;

revoke all on function public.count_user_rows() from public, anon, authenticated;

do $$
declare
  t text;
begin
  foreach t in array array[
    'reminders', 'notes', 'tags', 'note_tags', 'collections',
    'collection_items', 'events', 'people', 'routines', 'routine_logs',
    'grids', 'grid_cells', 'tasks', 'diagrams'
  ] loop
    -- AFTER: an upsert that updates an existing row is not an insert here.
    execute format(
      'create trigger %1$s_count_rows after insert or delete on public.%1$I '
      'for each row execute function public.count_user_rows()',
      t
    );
  end loop;
end;
$$;

-- Counters for the rows already there.
insert into public.user_usage (user_id, row_count)
select user_id, count(*)
from (
  select user_id from public.reminders
  union all select user_id from public.notes
  union all select user_id from public.tags
  union all select user_id from public.note_tags
  union all select user_id from public.collections
  union all select user_id from public.collection_items
  union all select user_id from public.events
  union all select user_id from public.people
  union all select user_id from public.routines
  union all select user_id from public.routine_logs
  union all select user_id from public.grids
  union all select user_id from public.grid_cells
  union all select user_id from public.tasks
  union all select user_id from public.diagrams
) rows
group by user_id;

-- 3. Image quota -----------------------------------------------------------

create function public.cover_count(owner_folder text)
returns bigint
language sql
stable
security definer
set search_path = ''
as $$
  select count(*)
  from storage.objects
  where bucket_id = 'covers'
    and name like owner_folder || '/%'
$$;

revoke all on function public.cover_count(text) from public, anon;
grant execute on function public.cover_count(text) to authenticated;

drop policy "covers: own folder insert" on storage.objects;
create policy "covers: own folder insert" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'covers'
    and (storage.foldername(name))[1] = (select auth.uid())::text
    and public.cover_count((select auth.uid())::text) < 3000
  );
