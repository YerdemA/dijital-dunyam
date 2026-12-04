import 'package:dijital_dunyam/features/tables/domain/grid.dart';

/// A merged block in shown-line indices.
typedef GridBlock = ({int row, int column, int rowSpan, int columnSpan});

/// Where a table's shown cells are: shown rows and columns, and the merged
/// blocks resolved to indices. Merges whose anchor is gone are ignored,
/// spans are cut at the table's edge and a merge overlapping an earlier one
/// is ignored, so any stored state draws.
class GridLayout {
  const new _(this.grid, this.rows, this.columns, this._blocks, this._owner);

  factory of(Grid grid) {
    final rows = grid.rows;
    final columns = grid.shownColumns;
    final rowIndex = {for (final (i, r) in rows.indexed) r.id: i};
    final columnIndex = {for (final (i, c) in columns.indexed) c.id: i};
    final blocks = <(int, int), GridBlock>{};
    final owner = <(int, int), (int, int)>{};
    for (final m in grid.style.merges) {
      final r = rowIndex[m.rowId];
      final c = columnIndex[m.columnId];
      if (r == null || c == null) continue;
      final rowSpan = m.rowSpan.clamp(1, rows.length - r);
      final columnSpan = m.columnSpan.clamp(1, columns.length - c);
      if (rowSpan == 1 && columnSpan == 1) continue;
      final cells = [
        for (var i = r; i < r + rowSpan; i++)
          for (var j = c; j < c + columnSpan; j++) (i, j),
      ];
      if (cells.any(owner.containsKey)) continue;
      for (final cell in cells) {
        owner[cell] = (r, c);
      }
      blocks[(r, c)] = (
        row: r,
        column: c,
        rowSpan: rowSpan,
        columnSpan: columnSpan,
      );
    }
    return GridLayout._(grid, rows, columns, blocks, owner);
  }

  final Grid grid;

  /// Rows, top to bottom.
  final List<GridLine> rows;

  /// Shown columns, left to right.
  final List<GridLine> columns;

  final Map<(int, int), GridBlock> _blocks;
  final Map<(int, int), (int, int)> _owner;

  /// The merged block covering the cell at [row] × [column], if any.
  GridBlock? blockAt(int row, int column) {
    final anchor = _owner[(row, column)];
    return anchor == null ? null : _blocks[anchor];
  }

  /// Every merged block.
  Iterable<GridBlock> get blocks => _blocks.values;

  /// Whether the cell is hidden under another one's merge.
  bool isCovered(int row, int column) {
    final anchor = _owner[(row, column)];
    return anchor != null && anchor != (row, column);
  }

  /// Whether a block at [row] × [column] of the given spans fits the table
  /// and overlaps no other block (the one anchored there may be replaced).
  bool canMerge(int row, int column, int rowSpan, int columnSpan) {
    if (row < 0 || column < 0 || rowSpan < 1 || columnSpan < 1) return false;
    if (row + rowSpan > rows.length) return false;
    if (column + columnSpan > columns.length) return false;
    for (var i = row; i < row + rowSpan; i++) {
      for (var j = column; j < column + columnSpan; j++) {
        final anchor = _owner[(i, j)];
        if (anchor != null && anchor != (row, column)) return false;
      }
    }
    return true;
  }

  /// Merges of [grid] that touch the line [lineId] (for dropping them when
  /// the line moves or is hidden).
  List<GridMerge> mergesTouching(GridAxis axis, String lineId) {
    final index = switch (axis) {
      GridAxis.row => rows.indexWhere((l) => l.id == lineId),
      GridAxis.column => columns.indexWhere((l) => l.id == lineId),
    };
    if (index < 0) return const [];
    final out = <GridMerge>[];
    for (final m in grid.style.merges) {
      final r = rows.indexWhere((l) => l.id == m.rowId);
      final c = columns.indexWhere((l) => l.id == m.columnId);
      final block = r < 0 || c < 0 ? null : _blocks[(r, c)];
      if (block == null) continue;
      final (start, span) = switch (axis) {
        GridAxis.row => (block.row, block.rowSpan),
        GridAxis.column => (block.column, block.columnSpan),
      };
      if (index >= start && index < start + span) out.add(m);
    }
    return out;
  }
}
