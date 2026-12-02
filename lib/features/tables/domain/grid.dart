import 'package:freezed_annotation/freezed_annotation.dart';

part 'grid.freezed.dart';

/// What a table was made from (picks its icon and default line labels).
enum GridKind {
  /// Class timetable: weekdays × lessons.
  lessons,

  /// Workout plan: 7 days × exercises.
  sport,

  /// Empty 3 × 3.
  blank,
}

/// Background color of a cell; `null` = none.
enum GridCellColor { yellow, orange, red, pink, purple, blue, teal, green }

/// The two directions of a table.
enum GridAxis { row, column }

/// A row or column: a stable id (cells refer to it) and its header label.
@freezed
abstract class GridLine with _$GridLine {
  const factory({required String id, required String label}) = _GridLine;
}

/// A user-made table (class timetable, workout plan, ...).
@freezed
abstract class Grid with _$Grid {
  const factory({
    required String id,
    required String name,
    required GridKind kind,

    /// Top to bottom; never empty.
    required List<GridLine> rows,

    /// Left to right; never empty.
    required List<GridLine> columns,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) = _Grid;

  const new _();

  List<GridLine> lines(GridAxis axis) => switch (axis) {
    GridAxis.row => rows,
    GridAxis.column => columns,
  };
}

/// Content of one cell. A cell without a row is empty.
@freezed
abstract class GridCell with _$GridCell {
  const factory({
    required String rowId,
    required String columnId,
    @Default('') String text,
    GridCellColor? color,
  }) = _GridCell;

  const new _();

  bool get isEmpty => text.isEmpty && color == null;
}

/// Limits of a table.
abstract final class GridLimits {
  /// Rows or columns per table.
  static const int maxLines = 50;

  /// Characters of a cell.
  static const int maxCellText = 200;
}
