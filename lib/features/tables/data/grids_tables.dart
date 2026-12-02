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
}
