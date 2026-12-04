import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:drift/drift.dart';

/// See [Grid] for the meaning of the columns.
@DataClassName('GridRow')
class Grids extends Table with SyncColumns {
  TextColumn get name => text()();
  TextColumn get kind => textEnum<GridKind>()();

  /// JSON list of `{"id": ..., "label": ...}`, top to bottom.
  TextColumn get rowLines => text()();

  /// JSON list of `{"id": ..., "label": ...}`, left to right.
  TextColumn get columnLines => text()();

  /// JSON list of the table's tags (`[{id, label, color}]`), schema v9.
  TextColumn get tags => text().withDefault(const Constant('[]'))();

  /// JSON of the table's look and merged cells (`{theme, headerColor,
  /// merges}`), schema v10.
  TextColumn get style => text().withDefault(const Constant('{}'))();

  /// A saved template (schema v11): listed in the "new table" sheet only.
  BoolColumn get isTemplate => boolean().withDefault(const Constant(false))();

  /// `SearchText.of(name)`; see core/utils (global search, Faz 5).
  TextColumn get searchText => text().withDefault(const Constant(''))();
}

/// One row per (table, row, column) that ever had content. Cells of a removed
/// line are kept (undo) and hidden by the repository.
@DataClassName('GridCellRow')
@TableIndex(
  name: 'grid_cells_position',
  columns: {#gridId, #rowId, #columnId},
  unique: true,
)
class GridCells extends Table with SyncColumns {
  TextColumn get gridId => text().references(Grids, #id)();

  /// [GridLine.id] of the row.
  TextColumn get rowId => text()();

  /// [GridLine.id] of the column.
  TextColumn get columnId => text()();
  TextColumn get content => text().withDefault(const Constant(''))();
  TextColumn get color => textEnum<GridCellColor>().nullable()();

  // Schema v9 (Faz 10.1): richer cells.
  BoolColumn get checked => boolean().nullable()();
  TextColumn get tagId => text().nullable()();
  TextColumn get emoji => text().nullable()();

  /// Floating date (UTC midnight).
  DateTimeColumn get date => dateTime().nullable()();
  TextColumn get note => text().nullable()();
}
