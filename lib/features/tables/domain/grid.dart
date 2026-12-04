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

  // Faz 10.3. Older app versions do not know these kinds.

  /// Weekly chores: tasks × 7 days, tick boxes.
  chores,

  /// Meal plan: breakfast / lunch / dinner × 7 days.
  meals,

  /// Shopping list: item, amount, aisle tag, tick box.
  shopping,

  /// Habit tracker (water, sleep, reading): habits × 7 days, tick boxes.
  tracker,

  /// Shift list: people × 7 days, shift tags.
  shifts,

  /// Packing list: item, tick box.
  travel,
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

/// Horizontal place of a line's texts.
enum GridAlign { start, center, end }

/// Text size of a line's cells.
enum GridTextSize { small, normal, large }

/// A row or column: a stable id (cells refer to it), its header label,
/// for columns the [type] of its cells, and how it looks.
@freezed
abstract class GridLine with _$GridLine {
  const factory({
    required String id,
    required String label,
    @Default(GridCellType.text) GridCellType type,

    /// Width (columns) or height (rows) as a multiple of the default,
    /// within [GridLimits.minSize]–[GridLimits.maxSize].
    @Default(1.0) double size,

    /// Hidden columns are kept with their cells but not shown.
    @Default(false) bool hidden,

    /// Background of the line's cells (a cell's own color wins).
    GridCellColor? color,
    @Default(false) bool bold,
    @Default(GridAlign.center) GridAlign align,
    @Default(GridTextSize.normal) GridTextSize textSize,
  }) = _GridLine;
}

/// Ready-made looks of a table (colors follow the app style).
enum GridTheme {
  /// Plain cells, gray headers (as before).
  plain,

  /// Every other row tinted.
  banded,

  /// Headers in the tables accent color.
  accent,

  /// Accent headers and tinted rows.
  colorful,
}

/// One merged block: the cell at [rowId] × [columnId] spans [rowSpan] rows
/// and [columnSpan] columns (counted over shown lines).
@freezed
abstract class GridMerge with _$GridMerge {
  const factory({
    required String rowId,
    required String columnId,
    @Default(1) int rowSpan,
    @Default(1) int columnSpan,
  }) = _GridMerge;
}

/// Table-wide look and merged cells.
@freezed
abstract class GridStyle with _$GridStyle {
  const factory({
    @Default(GridTheme.plain) GridTheme theme,

    /// Header color; `null` = the theme's.
    GridCellColor? headerColor,
    @Default(<GridMerge>[]) List<GridMerge> merges,

    /// Today's row / column is listed on the Today tab (Faz 10.4).
    @Default(false) bool showOnToday,
  }) = _GridStyle;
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
    @Default(GridStyle()) GridStyle style,

    /// A saved template: not listed with the tables, copied into new ones.
    @Default(false) bool isTemplate,
  }) = _Grid;

  const new _();

  List<GridLine> lines(GridAxis axis) => switch (axis) {
    GridAxis.row => rows,
    GridAxis.column => columns,
  };

  /// Columns that are shown, left to right.
  List<GridLine> get shownColumns => [
    for (final c in columns)
      if (!c.hidden) c,
  ];

  /// Hidden columns.
  List<GridLine> get hiddenColumns => [
    for (final c in columns)
      if (c.hidden) c,
  ];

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
  static const int maxLines = 100;

  /// Smallest and largest line size (multiple of the default).
  static const double minSize = 0.5;
  static const double maxSize = 4;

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
