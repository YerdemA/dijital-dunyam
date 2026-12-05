import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_palette.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_labels.dart';
import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:material_ui/material_ui.dart';

extension RoutineColorTheme on RoutineColor? {
  /// `null` → the routines accent of the current theme.
  Color resolve(BuildContext context) {
    final self = this;
    return self == null
        ? context.colors.routines
        : AppPalette.noteHues[self.name]!;
  }

  String label(AppLocalizations l10n) => switch (this) {
    null => l10n.routineColorDefault,
    RoutineColor.blue => l10n.noteColorBlue,
    RoutineColor.teal => l10n.noteColorTeal,
    RoutineColor.green => l10n.noteColorGreen,
    RoutineColor.yellow => l10n.noteColorYellow,
    RoutineColor.orange => l10n.noteColorOrange,
    RoutineColor.red => l10n.noteColorRed,
    RoutineColor.pink => l10n.noteColorPink,
    RoutineColor.purple => l10n.noteColorPurple,
  };
}

extension RoutineIconTheme on RoutineIcon {
  IconData get data => switch (this) {
    RoutineIcon.check => Icons.check_circle_outline,
    RoutineIcon.water => Icons.water_drop_outlined,
    RoutineIcon.run => Icons.directions_run,
    RoutineIcon.gym => Icons.fitness_center,
    RoutineIcon.walk => Icons.directions_walk,
    RoutineIcon.book => Icons.menu_book_outlined,
    RoutineIcon.study => Icons.school_outlined,
    RoutineIcon.meditate => Icons.self_improvement,
    RoutineIcon.sleep => Icons.bedtime_outlined,
    RoutineIcon.pill => Icons.medication_outlined,
    RoutineIcon.food => Icons.restaurant_outlined,
    RoutineIcon.clean => Icons.cleaning_services_outlined,
    RoutineIcon.plant => Icons.local_florist_outlined,
    RoutineIcon.music => Icons.music_note_outlined,
  };

  String label(AppLocalizations l10n) => switch (this) {
    RoutineIcon.check => l10n.routineIconCheck,
    RoutineIcon.water => l10n.routineIconWater,
    RoutineIcon.run => l10n.routineIconRun,
    RoutineIcon.gym => l10n.routineIconGym,
    RoutineIcon.walk => l10n.routineIconWalk,
    RoutineIcon.book => l10n.routineIconBook,
    RoutineIcon.study => l10n.routineIconStudy,
    RoutineIcon.meditate => l10n.routineIconMeditate,
    RoutineIcon.sleep => l10n.routineIconSleep,
    RoutineIcon.pill => l10n.routineIconPill,
    RoutineIcon.food => l10n.routineIconFood,
    RoutineIcon.clean => l10n.routineIconClean,
    RoutineIcon.plant => l10n.routineIconPlant,
    RoutineIcon.music => l10n.routineIconMusic,
  };
}

/// Localized texts of routines.
abstract final class RoutineLabels {
  /// "08:30" for a minute of day.
  static String time(AppLocalizations l10n, int minuteOfDay) =>
      EventLabels.time(
        l10n,
        DateTime(2000, 1, 1, minuteOfDay ~/ 60, minuteOfDay % 60),
      );

  /// "Her gün", "Pzt, Per", "3 günde bir".
  static String frequency(AppLocalizations l10n, Routine routine) =>
      switch (routine.frequency) {
        RoutineFrequency.daily => l10n.routineFrequencyDaily,
        RoutineFrequency.weekdays => () {
          final names = EventLabels.weekdays(l10n);
          return routine.weekdays.map((d) => names[d - 1]).join(', ');
        }(),
        RoutineFrequency.interval => l10n.routineEveryNDays(
          routine.intervalDays,
        ),
        RoutineFrequency.timesPerWeek => l10n.routineTimesPerWeek(
          routine.intervalDays,
        ),
        RoutineFrequency.timesPerMonth => l10n.routineTimesPerMonth(
          routine.intervalDays,
        ),
      };

  /// "Bu hafta 2/4" for a flexible routine.
  static String goal(AppLocalizations l10n, Routine routine, int done) =>
      routine.frequency == RoutineFrequency.timesPerMonth
      ? l10n.routineGoalMonth(done, routine.intervalDays)
      : l10n.routineGoalWeek(done, routine.intervalDays);

  /// Streak in days, or in weeks / months for a flexible routine.
  static String streak(AppLocalizations l10n, Routine routine, int count) =>
      switch (routine.frequency) {
        RoutineFrequency.timesPerWeek => l10n.routineStreakWeeks(count),
        RoutineFrequency.timesPerMonth => l10n.routineStreakMonths(count),
        _ => l10n.routineStreak(count),
      };

  /// "Her gün · 08:00, 20:00" (just the frequency without times).
  static String summary(AppLocalizations l10n, Routine routine) {
    final freq = frequency(l10n, routine);
    if (routine.times.isEmpty) return freq;
    return l10n.routineSummary(
      freq,
      routine.times.map((t) => time(l10n, t)).join(', '),
    );
  }
}
