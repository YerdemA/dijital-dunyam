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

/// What a column mainly holds: decides what a tap on its cells does (any
/// cell can still hold every kind of content).
enum GridCellType {
  /// Tap opens the cell editor.
  text,

  /// Tap ticks / unticks the box ("done" charts).
  checkbox,

  /// Tap opens the editor at the tags ("Matematik", "Bacak günü").
  tag,

  /// Tap picks a date.
  date,
}

/// A row or column: a stable id (cells refer to it), its header label and,
/// for columns, the [type] of its cells.
@freezed
abstract class GridLine with _$GridLine {
  const factory({
    required String id,
    required String label,
    @Default(GridCellType.text) GridCellType type,
  }) = _GridLine;
}

/// A colored label of a table, reused by its cells.
@freezed
abstract class GridTag with _$GridTag {
  const factory({
    required String id,
    required String label,
    required GridCellColor color,
  }) = _GridTag;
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

    /// The table's colored labels, in the order they were made.
    @Default(<GridTag>[]) List<GridTag> tags,
  }) = _Grid;

  const new _();

  List<GridLine> lines(GridAxis axis) => switch (axis) {
    GridAxis.row => rows,
    GridAxis.column => columns,
  };

  /// The tag called [id]; `null` for none or a removed tag.
  GridTag? tag(String? id) {
    if (id == null) return null;
    for (final t in tags) {
      if (t.id == id) return t;
    }
    return null;
  }

  /// The [GridCellType] of the column [columnId].
  GridCellType typeOf(String columnId) {
    for (final c in columns) {
      if (c.id == columnId) return c.type;
    }
    return GridCellType.text;
  }
}

/// Content of one cell. A cell without a row is empty.
@freezed
abstract class GridCell with _$GridCell {
  const factory({
    required String rowId,
    required String columnId,
    @Default('') String text,
    GridCellColor? color,

    /// The tick box: `null` = none, `false` = not done yet, `true` = done.
    bool? checked,

    /// A [GridTag] of the table.
    String? tagId,

    /// One emoji shown before the text.
    String? emoji,

    /// A calendar date (floating: UTC midnight).
    DateTime? date,

    /// Longer remark, shown when the cell is opened.
    String? note,
  }) = _GridCell;

  const new _();

  bool get isEmpty =>
      text.isEmpty &&
      color == null &&
      // `this.`: package:meta exports a top-level `checked`.
      this.checked == null &&
      tagId == null &&
      emoji == null &&
      date == null &&
      note == null;
}

/// Limits of a table.
abstract final class GridLimits {
  /// Rows or columns per table.
  static const int maxLines = 50;

  /// Characters of a cell.
  static const int maxCellText = 200;

  /// Characters of a cell's note.
  static const int maxNote = 1000;

  /// Tags per table.
  static const int maxTags = 30;

  /// Characters of a tag.
  static const int maxTagLabel = 30;

  /// Characters of a cell's emoji (one emoji can be several code units).
  static const int maxEmoji = 16;
}
