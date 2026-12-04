-- Richer table cells (Faz 10.1). Mirrors Drift schema v9: a table's colored
-- tags (JSON list in `grids.tags`) and a cell's tick box, tag, emoji, date
-- and note. Column content types live in the existing `column_lines` JSON.

alter table public.grids
  add column tags text not null default '[]';

alter table public.grid_cells
  add column checked boolean,
  add column tag_id text,
  add column emoji text,
  add column date timestamptz,
  add column note text;
