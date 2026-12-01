import 'package:dijital_dunyam/core/theme/app_palette.dart';
import 'package:flutter/material.dart';

/// Semantic, app-specific colors that Material's [ColorScheme] does not cover
/// (module accents, background layers). Light/dark pairs are resolved here.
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
  });

  static const AppColors light = AppColors(
    background: AppPalette.neutral50,
    notes: AppPalette.notesLight,
    lists: AppPalette.listsLight,
    calendar: AppPalette.calendarLight,
    birthdays: AppPalette.birthdaysLight,
    routines: AppPalette.routinesLight,
    tables: AppPalette.tablesLight,
  );

  static const AppColors dark = AppColors(
    background: AppPalette.neutral950,
    notes: AppPalette.notesDark,
    lists: AppPalette.listsDark,
    calendar: AppPalette.calendarDark,
    birthdays: AppPalette.birthdaysDark,
    routines: AppPalette.routinesDark,
    tables: AppPalette.tablesDark,
  );

  /// App canvas behind cards and navigation.
  final Color background;

  // Module accent colors.
  final Color notes;
  final Color lists;
  final Color calendar;
  final Color birthdays;
  final Color routines;
  final Color tables;

  @override
  AppColors copyWith({
    Color? background,
    Color? notes,
    Color? lists,
    Color? calendar,
    Color? birthdays,
    Color? routines,
    Color? tables,
  }) {
    return AppColors(
      background: background ?? this.background,
      notes: notes ?? this.notes,
      lists: lists ?? this.lists,
      calendar: calendar ?? this.calendar,
      birthdays: birthdays ?? this.birthdays,
      routines: routines ?? this.routines,
      tables: tables ?? this.tables,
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
    );
  }
}
