import 'package:dijital_dunyam/features/tables/domain/grid.dart';

/// User tables and their cells. Results are filtered `deletedAt IS NULL`.
abstract interface class GridRepository {
  /// Most recently changed first.
  Stream<List<Grid>> watchGrids();

  Future<List<Grid>> getGrids();

  Stream<Grid?> watchGrid(String id);

  Future<Grid?> getGrid(String id);

  /// Tables whose name or any cell text matches every term of [query],
  /// latest changed first; empty for a blank query.
  Stream<List<Grid>> searchGrids(String query);

  /// Creates a table with one line per label. Throws [ArgumentError] for a
  /// blank name, no rows or columns, or more than [GridLimits.maxLines].
  Future<Grid> createGrid({
    required String name,
    required GridKind kind,
    required List<String> rows,
    required List<String> columns,
  });

  /// Throws [ArgumentError] for a blank name.
  Future<void> renameGrid(String id, String name);

  Future<void> deleteGrid(String id);

  Future<void> restoreGrid(String id);

  /// Inserts a line at [index] (default: at the end) and returns it. Throws
  /// [StateError] when the table already has [GridLimits.maxLines].
  Future<GridLine> addLine(
    String gridId,
    GridAxis axis, {
    required String label,
    int? index,
  });

  Future<void> renameLine(
    String gridId,
    GridAxis axis,
    String lineId,
    String label,
  );

  /// Removes a line and returns its position (for [restoreLine]); its cells
  /// are kept for an undo. Throws [StateError] for the last line.
  Future<int> removeLine(String gridId, GridAxis axis, String lineId);

  /// Puts a removed [line] back at [index], with its cells.
  Future<void> restoreLine(
    String gridId,
    GridAxis axis,
    GridLine line,
    int index,
  );

  /// Non-empty cells of a table (of current lines only).
  Stream<List<GridCell>> watchCells(String gridId);

  Future<List<GridCell>> getCells(String gridId);

  /// Writes a cell (text is trimmed; empty text and no color clears it).
  Future<void> setCell(
    String gridId,
    String rowId,
    String columnId, {
    required String text,
    GridCellColor? color,
  });
}
