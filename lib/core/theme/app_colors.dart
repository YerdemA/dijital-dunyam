import 'package:dijital_dunyam/core/theme/app_palette.dart';
import 'package:material_ui/material_ui.dart';

/// Semantic, app-specific colors that Material's [ColorScheme] does not cover
/// (module accents, background layers), resolved for one style + brightness.
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const new({
    required this.background,
    required this.notes,
    required this.lists,
    required this.calendar,
    required this.birthdays,
    required this.routines,
    required this.tables,
    required this.tasks,
    required this.diagrams,
  });

  factory from(StylePalette palette, Brightness brightness) {
    final isDark = brightness == Brightness.dark;
    final accents = isDark ? palette.dark : palette.light;
    return AppColors(
      background: isDark ? palette.backgroundDark : palette.backgroundLight,
      notes: accents.notes,
      lists: accents.lists,
      calendar: accents.calendar,
      birthdays: accents.birthdays,
      routines: accents.routines,
      tables: accents.tables,
      tasks: accents.tasks,
      diagrams: accents.diagrams,
    );
  }

  /// App canvas behind cards and navigation.
  final Color background;

  // Module accent colors.
  final Color notes;
  final Color lists;
  final Color calendar;
  final Color birthdays;
  final Color routines;
  final Color tables;
  final Color tasks;
  final Color diagrams;

  @override
  AppColors copyWith({
    Color? background,
    Color? notes,
    Color? lists,
    Color? calendar,
    Color? birthdays,
    Color? routines,
    Color? tables,
    Color? tasks,
    Color? diagrams,
  }) {
    return AppColors(
      background: background ?? this.background,
      notes: notes ?? this.notes,
      lists: lists ?? this.lists,
      calendar: calendar ?? this.calendar,
      birthdays: birthdays ?? this.birthdays,
      routines: routines ?? this.routines,
      tables: tables ?? this.tables,
      tasks: tasks ?? this.tasks,
      diagrams: diagrams ?? this.diagrams,
    );
  }

  @override
  AppColors lerp(covariant AppColors? other, double t) {
    if (other == null) return this;
    return AppColors(
      background: Color.lerp(background, other.background, t)!,
      notes: Color.lerp(notes, other.notes, t)!,
      lists: Color.lerp(lists, other.lists, t)!,
      calendar: Color.lerp(calendar, other.calendar, t)!,
      birthdays: Color.lerp(birthdays, other.birthdays, t)!,
      routines: Color.lerp(routines, other.routines, t)!,
      tables: Color.lerp(tables, other.tables, t)!,
      tasks: Color.lerp(tasks, other.tasks, t)!,
      diagrams: Color.lerp(diagrams, other.diagrams, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppColors &&
      other.background == background &&
      other.notes == notes &&
      other.lists == lists &&
      other.calendar == calendar &&
      other.birthdays == birthdays &&
      other.routines == routines &&
      other.tables == tables &&
      other.tasks == tasks &&
      other.diagrams == diagrams;

  @override
  int get hashCode => Object.hash(
    background,
    notes,
    lists,
    calendar,
    birthdays,
    routines,
    tables,
    tasks,
    diagrams,
  );
}
