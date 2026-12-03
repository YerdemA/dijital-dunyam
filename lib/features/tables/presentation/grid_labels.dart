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
  };

  /// Template name, also the default name of a new table.
  String label(AppLocalizations l10n) => switch (this) {
    GridKind.lessons => l10n.gridKindLessons,
    GridKind.sport => l10n.gridKindSport,
    GridKind.blank => l10n.gridKindBlank,
  };

  String hint(AppLocalizations l10n) => switch (this) {
    GridKind.lessons => l10n.gridKindLessonsHint,
    GridKind.sport => l10n.gridKindSportHint,
    GridKind.blank => l10n.gridKindBlankHint,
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

  /// "Pazartesi" .. "Pazar".
  static List<String> dayNames(AppLocalizations l10n) {
    final format = DateFormat.EEEE(l10n.localeName);
    // 2024-01-01 was a Monday.
    return [
      for (var i = 0; i < DateTime.daysPerWeek; i++)
        format.format(DateTime(2024, 1, 1 + i)),
    ];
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
          GridKind.blank => '$n',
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
