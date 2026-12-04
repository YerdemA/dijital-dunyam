-- Diagrams (Faz 11): boxes and arrows on a canvas. Mirrors the Drift table
-- `diagrams` (schema v12); the boxes and arrows are one JSON document.

create table public.diagrams (
  name text not null,
  kind text not null default 'blank',
  document text not null default '{}',
  search_text text not null default '',
  id uuid primary key,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  user_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  server_updated_at timestamptz not null default now()
);

create index diagrams_user_changes
  on public.diagrams (user_id, server_updated_at);

-- Same order as the other tables: `*_keep_newer` runs before `*_touch`.
create trigger diagrams_keep_newer
  before update on public.diagrams
  for each row execute function public.keep_newer_row();
create trigger diagrams_touch
  before insert or update on public.diagrams
  for each row execute function public.touch_server_updated_at();

alter table public.diagrams enable row level security;

create policy "own rows: select" on public.diagrams
  for select to authenticated
  using ((select auth.uid()) = user_id);
create policy "own rows: insert" on public.diagrams
  for insert to authenticated
  with check ((select auth.uid()) = user_id);
create policy "own rows: update" on public.diagrams
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
create policy "own rows: delete" on public.diagrams
  for delete to authenticated
  using ((select auth.uid()) = user_id);

revoke all on public.diagrams from anon;
