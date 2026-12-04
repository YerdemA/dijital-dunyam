-- Table look and merged cells (Faz 10.2). Mirrors Drift schema v10: JSON
-- `{theme, headerColor, merges}` in `grids.style`. Line sizes, hidden
-- columns and line styles live in the existing `row_lines` / `column_lines`
-- JSON.

alter table public.grids
  add column style text not null default '{}';
