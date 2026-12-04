-- Tasks (Faz 9.3): to-dos with an optional due date, time, priority and
-- repeat rule. Mirrors the Drift table `tasks` (schema v8); their reminders
-- live in `reminders` (source_type 'task').

create table public.tasks (
  title text not null,
  note text,
  due_date timestamptz,
  due_minute integer,
  priority text not null default 'none',
  rrule text,
  completed_at timestamptz,
  search_text text not null default '',
  id uuid primary key,
  created_at timestamptz not null,
  updated_at timestamptz not null,
  deleted_at timestamptz,
  user_id uuid not null default auth.uid()
    references auth.users (id) on delete cascade,
  server_updated_at timestamptz not null default now()
);

create index tasks_user_changes on public.tasks (user_id, server_updated_at);

-- Same order as the other tables: `*_keep_newer` runs before `*_touch`.
create trigger tasks_keep_newer
  before update on public.tasks
  for each row execute function public.keep_newer_row();
create trigger tasks_touch
  before insert or update on public.tasks
  for each row execute function public.touch_server_updated_at();

alter table public.tasks enable row level security;

create policy "own rows: select" on public.tasks
  for select to authenticated
  using ((select auth.uid()) = user_id);
create policy "own rows: insert" on public.tasks
  for insert to authenticated
  with check ((select auth.uid()) = user_id);
create policy "own rows: update" on public.tasks
  for update to authenticated
  using ((select auth.uid()) = user_id)
  with check ((select auth.uid()) = user_id);
create policy "own rows: delete" on public.tasks
  for delete to authenticated
  using ((select auth.uid()) = user_id);

revoke all on public.tasks from anon;
