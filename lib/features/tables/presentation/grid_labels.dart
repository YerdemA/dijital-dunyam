import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_palette.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

extension GridKindLabels on GridKind {
  IconData get icon => switch (this) {
    GridKind.lessons => Icons.school_outlined,
    GridKind.sport => Icons.fitness_center,
    GridKind.blank => Icons.grid_on,
    GridKind.chores => Icons.cleaning_services_outlined,
    GridKind.meals => Icons.restaurant_outlined,
    GridKind.shopping => Icons.shopping_cart_outlined,
    GridKind.tracker => Icons.water_drop_outlined,
    GridKind.shifts => Icons.badge_outlined,
    GridKind.travel => Icons.luggage_outlined,
  };

  /// Template name, also the default name of a new table.
  String label(AppLocalizations l10n) => switch (this) {
    GridKind.lessons => l10n.gridKindLessons,
    GridKind.sport => l10n.gridKindSport,
    GridKind.blank => l10n.gridKindBlank,
    GridKind.chores => l10n.gridKindChores,
    GridKind.meals => l10n.gridKindMeals,
    GridKind.shopping => l10n.gridKindShopping,
    GridKind.tracker => l10n.gridKindTracker,
    GridKind.shifts => l10n.gridKindShifts,
    GridKind.travel => l10n.gridKindTravel,
  };

  String hint(AppLocalizations l10n) => switch (this) {
    GridKind.lessons => l10n.gridKindLessonsHint,
    GridKind.sport => l10n.gridKindSportHint,
    GridKind.blank => l10n.gridKindBlankHint,
    GridKind.chores => l10n.gridKindChoresHint,
    GridKind.meals => l10n.gridKindMealsHint,
    GridKind.shopping => l10n.gridKindShoppingHint,
    GridKind.tracker => l10n.gridKindTrackerHint,
    GridKind.shifts => l10n.gridKindShiftsHint,
    GridKind.travel => l10n.gridKindTravelHint,
  };
}

/// Theme-aware cell colors.
extension GridCellColorTheme on GridCellColor? {
  /// Cell background: the hue mixed into [base] (like note cards).
  Color background(BuildContext context, Color base) {
    final self = this;
    if (self == null) return base;
    final dark = context.colorScheme.brightness == Brightness.dark;
    return Color.lerp(
      base,
      AppPalette.noteHues[self.name],
      dark ? AppPalette.noteTintDark : AppPalette.noteTintLight,
    )!;
  }

  /// Swatch of the picker (the pure hue, or the surface for none).
  Color swatch(BuildContext context) {
    final self = this;
    return self == null
        ? context.colorScheme.surfaceContainerHighest
        : AppPalette.noteHues[self.name]!;
  }

  String label(AppLocalizations l10n) => switch (this) {
    null => l10n.noteColorNone,
    GridCellColor.yellow => l10n.noteColorYellow,
    GridCellColor.orange => l10n.noteColorOrange,
    GridCellColor.red => l10n.noteColorRed,
    GridCellColor.pink => l10n.noteColorPink,
    GridCellColor.purple => l10n.noteColorPurple,
    GridCellColor.blue => l10n.noteColorBlue,
    GridCellColor.teal => l10n.noteColorTeal,
    GridCellColor.green => l10n.noteColorGreen,
  };
}

/// Starting lines of the templates and labels of added lines.
abstract final class GridTemplates {
  static const int lessonCount = 8;
  static const int schoolDays = 5;
  static const int exerciseCount = 4;
  static const int blankSize = 3;
  static const int shoppingRows = 10;
  static const int shiftPeople = 4;

  /// Empty rows after the ready items of a packing list.
  static const int travelSpare = 4;

  /// A `|`-separated ARB list.
  static List<String> _split(String list) => list.split('|');

  /// "Pazartesi" .. "Pazar".
  static List<String> dayNames(AppLocalizations l10n) {
    final format = DateFormat.EEEE(l10n.localeName);
    // 2024-01-01 was a Monday.
    return [
      for (var i = 0; i < DateTime.daysPerWeek; i++)
        format.format(DateTime(2024, 1, 1 + i)),
    ];
  }

  /// Everything a new table of [kind] starts with.
  static GridTemplateSpec spec(AppLocalizations l10n, GridKind kind) {
    final days = dayNames(l10n);
    List<String> numbers(int count) => [for (var n = 1; n <= count; n++) '$n'];
    switch (kind) {
      case GridKind.lessons || GridKind.sport || GridKind.blank:
        final l = lines(l10n, kind);
        return (
          rows: l.rows,
          columns: l.columns,
          columnTypes: const [],
          tags: const [],
          cells: const {},
          style: const GridStyle(),
        );
      case GridKind.chores || GridKind.tracker:
        return (
          rows: _split(
            kind == GridKind.chores
                ? l10n.gridChoresRows
                : l10n.gridTrackerRows,
          ),
          columns: days,
          columnTypes: [for (final _ in days) GridCellType.checkbox],
          tags: const [],
          cells: const {},
          style: const GridStyle(theme: GridTheme.banded),
        );
      case GridKind.meals:
        return (
          rows: _split(l10n.gridMealsRows),
          columns: days,
          columnTypes: const [],
          tags: const [],
          cells: const {},
          style: const GridStyle(theme: GridTheme.accent),
        );
      case GridKind.shopping:
        final colors = [
          GridCellColor.green,
          GridCellColor.orange,
          GridCellColor.yellow,
          GridCellColor.blue,
        ];
        return (
          rows: numbers(shoppingRows),
          columns: _split(l10n.gridShoppingColumns),
          columnTypes: const [
            GridCellType.text,
            GridCellType.text,
            GridCellType.tag,
            GridCellType.checkbox,
          ],
          tags: [
            for (final (i, label) in _split(l10n.gridShoppingTags).indexed)
              (label: label, color: colors[i % colors.length]),
          ],
          cells: const {},
          style: const GridStyle(theme: GridTheme.banded),
        );
      case GridKind.shifts:
        final colors = [
          GridCellColor.yellow,
          GridCellColor.orange,
          GridCellColor.purple,
          GridCellColor.green,
        ];
        return (
          rows: [for (var n = 1; n <= shiftPeople; n++) l10n.gridPersonRow(n)],
          columns: days,
          columnTypes: [for (final _ in days) GridCellType.tag],
          tags: [
            for (final (i, label) in _split(l10n.gridShiftTags).indexed)
              (label: label, color: colors[i % colors.length]),
          ],
          cells: const {},
          style: const GridStyle(theme: GridTheme.accent),
        );
      case GridKind.travel:
        final items = _split(l10n.gridTravelItems);
        return (
          rows: numbers(items.length + travelSpare),
          columns: _split(l10n.gridTravelColumns),
          columnTypes: const [GridCellType.text, GridCellType.checkbox],
          tags: const [],
          cells: {
            for (final (i, item) in items.indexed)
              (i, 0): (text: item, tag: null),
          },
          style: const GridStyle(theme: GridTheme.banded),
        );
    }
  }

  static ({List<String> rows, List<String> columns}) lines(
    AppLocalizations l10n,
    GridKind kind,
  ) => switch (kind) {
    GridKind.lessons => (
      rows: [for (var n = 1; n <= lessonCount; n++) l10n.gridLessonRow(n)],
      columns: dayNames(l10n).take(schoolDays).toList(),
    ),
    GridKind.sport => (
      rows: [for (var n = 1; n <= exerciseCount; n++) l10n.gridSportRow(n)],
      columns: dayNames(l10n),
    ),
    GridKind.blank => (
      rows: [for (var n = 1; n <= blankSize; n++) '$n'],
      columns: [for (var i = 0; i < blankSize; i++) letter(i)],
    ),
    _ => (rows: spec(l10n, kind).rows, columns: spec(l10n, kind).columns),
  };

  /// Label of a line inserted at [index]: the next lesson / exercise
  /// number, the next day after a day column, or a letter / number.
  static String newLine(
    AppLocalizations l10n,
    Grid grid,
    GridAxis axis,
    int index,
  ) {
    final lines = grid.lines(axis);
    final n = lines.length + 1;
    switch (axis) {
      case GridAxis.row:
        return switch (grid.kind) {
          GridKind.lessons => l10n.gridLessonRow(n),
          GridKind.sport => l10n.gridSportRow(n),
          GridKind.shifts => l10n.gridPersonRow(n),
          GridKind.blank ||
          GridKind.chores ||
          GridKind.meals ||
          GridKind.shopping ||
          GridKind.tracker ||
          GridKind.travel => '$n',
        };
      case GridAxis.column:
        final days = dayNames(l10n);
        final before = index > 0 ? days.indexOf(lines[index - 1].label) : -1;
        if (before >= 0) {
          final next = days[(before + 1) % days.length];
          if (!lines.any((l) => l.label == next)) return next;
        }
        return letter(index);
    }
  }

  /// The line of a day-based table (ders, spor, yemek...) that is [day]'s
  /// weekday: a shown column, else a row, whose label is a day name
  /// ("Pazartesi" or "Pzt"). An axis counts only with at least two day
  /// labels, so a lone "Cuma" column is not taken for a week.
  static ({GridAxis axis, GridLine line})? todayLine(
    AppLocalizations l10n,
    Grid grid,
    DateTime day,
  ) {
    final long = DateFormat.EEEE(l10n.localeName);
    final short = DateFormat.E(l10n.localeName);
    String norm(String s) => s.trim().toLowerCase();
    // weekday 1 = Monday; 2024-01-01 was a Monday.
    int? weekdayOf(String label) {
      final l = norm(label);
      for (var i = 0; i < DateTime.daysPerWeek; i++) {
        final d = DateTime(2024, 1, 1 + i);
        if (l == norm(long.format(d)) || l == norm(short.format(d))) {
          return i + 1;
        }
      }
      return null;
    }

    for (final (axis, lines) in [
      (GridAxis.column, grid.shownColumns),
      (GridAxis.row, grid.rows),
    ]) {
      final days = [for (final l in lines) (l, weekdayOf(l.label))];
      if (days.where((d) => d.$2 != null).length < 2) continue;
      for (final (line, weekday) in days) {
        if (weekday == day.weekday) return (axis: axis, line: line);
      }
      return null;
    }
    return null;
  }

  /// A, B, ..., Z, AA, AB, ...
  static String letter(int index) {
    const a = 65;
    const count = 26;
    final buffer = StringBuffer();
    var i = index;
    do {
      buffer.write(String.fromCharCode(a + i % count));
      i = i ~/ count - 1;
    } while (i >= 0);
    return buffer.toString().split('').reversed.join();
  }
}

/// What a template makes: lines, column types, tags, starting cell texts
/// (row index, column index) and look.
typedef GridTemplateSpec = ({
  List<String> rows,
  List<String> columns,
  List<GridCellType> columnTypes,
  List<({String label, GridCellColor color})> tags,
  Map<(int, int), ({String text, String? tag})> cells,
  GridStyle style,
});
