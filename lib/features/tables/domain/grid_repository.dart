import 'package:dijital_dunyam/features/tables/domain/grid.dart';

/// User tables and their cells. Results are filtered `deletedAt IS NULL`.
abstract interface class GridRepository {
  /// Most recently changed first; templates are left out.
  Stream<List<Grid>> watchGrids();

  /// Saved templates, by name.
  Stream<List<Grid>> watchTemplates();

  Future<List<Grid>> getGrids();

  Stream<Grid?> watchGrid(String id);

  Future<Grid?> getGrid(String id);

  /// Tables whose name or any cell text matches every term of [query],
  /// latest changed first; empty for a blank query.
  Stream<List<Grid>> searchGrids(String query);

  /// Creates a table with one line per label. [columnTypes] go with the
  /// columns in order, [tags] are made first, and [cells] (row index,
  /// column index) get text and, by tag label, a tag. Throws
  /// [ArgumentError] for a blank name, no rows or columns, or more than
  /// [GridLimits.maxLines].
  Future<Grid> createGrid({
    required String name,
    required GridKind kind,
    required List<String> rows,
    required List<String> columns,
    List<GridCellType> columnTypes = const [],
    List<({String label, GridCellColor color})> tags = const [],
    Map<(int, int), ({String text, String? tag})> cells = const {},
    GridStyle style = const GridStyle(),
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

  /// Writes a cell's text and color, keeping its other content (text is
  /// trimmed).
  Future<void> setCell(
    String gridId,
    String rowId,
    String columnId, {
    required String text,
    GridCellColor? color,
  });

  /// Writes all of a cell's content ([GridCell.isEmpty] clears it). Text,
  /// emoji and note are trimmed (blank → none), a date must be floating.
  /// Throws [ArgumentError] for too long texts or an unknown row / column.
  Future<void> saveCell(String gridId, GridCell cell);

  /// Ticks an unticked (or box-less) cell, unticks a ticked one; returns
  /// the new state.
  Future<bool> toggleCheck(String gridId, String rowId, String columnId);

  /// Sets what the cells of column [columnId] mainly hold.
  Future<void> setColumnType(String gridId, String columnId, GridCellType type);

  /// Adds a tag (no [id]) or changes the tag [id]. Throws [ArgumentError]
  /// for a blank or too long label, [StateError] past
  /// [GridLimits.maxTags].
  Future<GridTag> saveTag(
    String gridId, {
    required String label,
    required GridCellColor color,
    String? id,
  });

  /// Removes a tag and takes it off its cells.
  Future<void> removeTag(String gridId, String tagId);

  /// Changes a line's look, size or hidden state ([line] carries its id;
  /// label and type are kept as given). Hiding a column or resizing keeps
  /// its cells; merges across a column being hidden are dropped.
  Future<void> updateLine(String gridId, GridAxis axis, GridLine line);

  /// Moves a line to [index] (in all lines of that axis); merges across it
  /// are dropped.
  Future<void> moveLine(String gridId, GridAxis axis, String lineId, int index);

  /// Copies a line with its cells right after it, labelled [label]. Throws
  /// [StateError] when the table already has [GridLimits.maxLines].
  Future<GridLine> duplicateLine(
    String gridId,
    GridAxis axis,
    String lineId, {
    required String label,
  });

  /// A new table with the same lines, cells, tags and look. [asTemplate]
  /// makes it a template (or, from a template, a table); [clearChecks]
  /// unticks every tick box ("Yeni hafta").
  Future<Grid> duplicateGrid(
    String gridId, {
    required String name,
    bool asTemplate = false,
    bool clearChecks = false,
  });

  /// Lists (or stops listing) today's row / column on the Today tab.
  Future<void> setShowOnToday(String gridId, {required bool show});

  /// Sets the table's theme and header color (merges are kept).
  Future<void> setTheme(
    String gridId, {
    required GridTheme theme,
    GridCellColor? headerColor,
  });

  /// Makes the cell at [rowId] × [columnId] span [rowSpan] × [columnSpan]
  /// shown lines (1 × 1 unmerges). Throws [StateError] when the block does
  /// not fit or overlaps another merge.
  Future<void> setMerge(
    String gridId,
    String rowId,
    String columnId, {
    required int rowSpan,
    required int columnSpan,
  });
}
