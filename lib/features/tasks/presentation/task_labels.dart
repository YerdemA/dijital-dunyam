import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_labels.dart';
import 'package:dijital_dunyam/features/tasks/domain/task.dart';
import 'package:material_ui/material_ui.dart';

/// Localized texts and colors of tasks.
abstract final class TaskLabels {
  static String priority(AppLocalizations l10n, TaskPriority p) => switch (p) {
    TaskPriority.none => l10n.taskPriorityNone,
    TaskPriority.low => l10n.taskPriorityLow,
    TaskPriority.medium => l10n.taskPriorityMedium,
    TaskPriority.high => l10n.taskPriorityHigh,
  };

  /// Ring color of the check button.
  static Color priorityColor(BuildContext context, TaskPriority p) =>
      switch (p) {
        TaskPriority.none => context.colorScheme.outline,
        TaskPriority.low => context.colors.calendar,
        TaskPriority.medium => context.colors.tasks,
        TaskPriority.high => context.colorScheme.error,
      };

  static String group(AppLocalizations l10n, TaskGroup g) => switch (g) {
    TaskGroup.overdue => l10n.taskGroupOverdue,
    TaskGroup.today => l10n.taskGroupToday,
    TaskGroup.tomorrow => l10n.taskGroupTomorrow,
    TaskGroup.upcoming => l10n.taskGroupUpcoming,
    TaskGroup.someday => l10n.taskGroupSomeday,
  };

  /// "Bugün", "Yarın", "Dün" or the date, with " · 14:00" for a time;
  /// `null` without a due date. [today] is a floating date.
  static String? due(AppLocalizations l10n, Task task, DateTime today) {
    final date = task.dueDate;
    if (date == null) return null;
    final String day;
    if (date == today) {
      day = l10n.taskDueToday;
    } else if (date == DateTime.utc(today.year, today.month, today.day + 1)) {
      day = l10n.taskDueTomorrow;
    } else if (date == DateTime.utc(today.year, today.month, today.day - 1)) {
      day = l10n.taskDueYesterday;
    } else {
      day = EventLabels.date(l10n, date);
    }
    final minute = task.dueMinute;
    if (minute == null) return day;
    return '$day · ${time(l10n, minute)}';
  }

  /// "14:30" for a minute of the day.
  static String time(AppLocalizations l10n, int minute) =>
      EventLabels.time(l10n, DateTime(2000, 1, 1, minute ~/ 60, minute % 60));
}
