-- Dijital Dünyam: cloud copy of the device database (Faz 6).
--
-- The device (Drift/SQLite) is the source of truth and validates the data
-- (foreign keys, CHECKs, unique keys). The cloud is a per-user row store:
--   * same table and column names as the device (`lib/**/data/*_table*.dart`),
--     minus the device-only `is_dirty` and the device-only `app_settings`;
--   * `user_id` owns every row; RLS limits each user to their own rows;
--   * `server_updated_at` is the server's clock, set on every write. Devices
--     pull "rows changed since my last pull" by it (device clocks differ);
--   * last writer wins by the device's `updated_at`: an older copy never
--     overwrites a newer one (trigger below), so pushes can be retried.
-- No foreign keys or unique keys besides `id`: rows arrive table by table
-- and a routine check made on two devices must not block a push.

-- Shared trigger functions ---------------------------------------------------

create or replace function public.touch_server_updated_at()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  new.server_updated_at := now();
  return new;
end;
$$;

-- Keeps the newer row: an update carrying an older `updated_at` is skipped.
create or replace function public.keep_newer_row()
returns trigger
language plpgsql
set search_path = ''
as $$
begin
  if new.updated_at < old.updated_at then
    return null;
  end if;
  return new;
end;
$$;

-- Tables ---------------------------------------------------------------------
-- Every table gets the common columns from `sync_columns.dart`.

create table public.reminders (
  source_type text not null,
  source_id text,
  minutes_before integer not null default 0,
  fire_at timestamptz,
  title text,
  body text
);

create table public.notes (
  title text not null default '',
  body text not null default '',
  kind text not null default 'text',
  checklist text not null default '[]',
  color text,
  is_pinned boolean not null default false,
  search_text text not null default ''
);

create table public.tags (
  name text not null,
  name_key text not null
);

create table public.note_tags (
  note_id uuid not null,
  tag_id uuid not null
);

create table public.collections (
  name text not null,
  template text not null
);

create table public.collection_items (
  collection_id uuid not null,
  title text not null,
  subtitle text,
  status text not null default 'planned',
  rating integer,
  note text,
  cover_file text,
  finished_at timestamptz,
  search_text text not null default ''
);

create table public.events (
  title text not null,
  note text,
  all_day boolean not null default false,
  start_at timestamptz not null,
  end_at timestamptz not null,
  time_zone text not null,
  rrule text,
  ex_dates text not null default '[]',
  color text,
  search_text text not null default ''
);

create table public.people (
  name text not null,
  month integer not null,
  day integer not null,
  year integer,
  note text,
  search_text text not null default ''
);

create table public.routines (
  name text not null,
  frequency text not null,
  weekdays integer not null default 0,
  interval_days integer not null default 1,
  start_date timestamptz not null,
  times text not null default '[]',
  remind boolean not null default true,
  icon text not null,
  color text,
  search_text text not null default ''
);

create table public.routine_logs (
  routine_id uuid not null,
  day timestamptz not null,
  slot integer not null,
  completed_at timestamptz,
  snoozed_until timestamptz
);

create table public.grids (
  name text not null,
  kind text not null,
  row_lines text not null,
  column_lines text not null,
  search_text text not null default ''
);

create table public.grid_cells (
  grid_id uuid not null,
  row_id text not null,
  column_id text not null,
  content text not null default '',
  color text
);

-- Common columns, RLS and triggers for every synced table -------------------

do $$
declare
  t text;
begin
  foreach t in array array[
    'reminders', 'notes', 'tags', 'note_tags', 'collections',
    'collection_items', 'events', 'people', 'routines', 'routine_logs',
    'grids', 'grid_cells'
  ]
  loop
    execute format($f$
      alter table public.%1$I
        add column id uuid primary key,
        add column created_at timestamptz not null,
        add column updated_at timestamptz not null,
        add column deleted_at timestamptz,
        add column user_id uuid not null default auth.uid()
          references auth.users (id) on delete cascade,
        add column server_updated_at timestamptz not null default now();

      create index %1$s_user_changes
        on public.%1$I (user_id, server_updated_at);

      create trigger %1$s_keep_newer
        before update on public.%1$I
        for each row execute function public.keep_newer_row();
      create trigger %1$s_touch
        before insert or update on public.%1$I
        for each row execute function public.touch_server_updated_at();

      alter table public.%1$I enable row level security;

      create policy "own rows: select" on public.%1$I
        for select to authenticated
        using ((select auth.uid()) = user_id);
      create policy "own rows: insert" on public.%1$I
        for insert to authenticated
        with check ((select auth.uid()) = user_id);
      create policy "own rows: update" on public.%1$I
        for update to authenticated
        using ((select auth.uid()) = user_id)
        with check ((select auth.uid()) = user_id);
      create policy "own rows: delete" on public.%1$I
        for delete to authenticated
        using ((select auth.uid()) = user_id);

      revoke all on public.%1$I from anon;
    $f$, t);
  end loop;
end;
$$;

-- Trigger order: Postgres runs BEFORE triggers by name, so `*_keep_newer`
-- (skips stale updates) runs before `*_touch` (stamps the server time).

-- Cover images ----------------------------------------------------------------
-- Private bucket; objects live under `<user id>/<file name>`.

insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values (
  'covers',
  'covers',
  false,
  5242880,
  array['image/jpeg', 'image/png', 'image/webp', 'image/gif', 'image/bmp', 'image/heic']
);

create policy "covers: own folder select" on storage.objects
  for select to authenticated
  using (
    bucket_id = 'covers'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
create policy "covers: own folder insert" on storage.objects
  for insert to authenticated
  with check (
    bucket_id = 'covers'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
create policy "covers: own folder update" on storage.objects
  for update to authenticated
  using (
    bucket_id = 'covers'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
create policy "covers: own folder delete" on storage.objects
  for delete to authenticated
  using (
    bucket_id = 'covers'
    and (storage.foldername(name))[1] = (select auth.uid())::text
  );
