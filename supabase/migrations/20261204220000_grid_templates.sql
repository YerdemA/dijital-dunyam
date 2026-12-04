-- Saved table templates (Faz 10.3). Mirrors Drift schema v11: a template
-- is a grid with `is_template = true`, listed only when making a table.

alter table public.grids
  add column is_template boolean not null default false;
