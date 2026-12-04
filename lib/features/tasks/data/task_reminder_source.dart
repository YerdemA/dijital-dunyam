import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/notifications/reminder_occurrence.dart';
import 'package:dijital_dunyam/core/utils/time_zones.dart';
import 'package:dijital_dunyam/features/tasks/domain/task.dart';
import 'package:dijital_dunyam/features/tasks/domain/task_repository.dart';
import 'package:timezone/timezone.dart' as tz;

/// Notifications for task reminders: each open, dated task fires
/// `minutesBefore` its due time ([TaskSchedule.dueWall], on the wall clock
/// of the device zone). A repeating task reminds only of its current date;
/// ticking it off moves the reminder to the next one.
class TaskReminderSource implements ReminderSource {
  new(this._tasks, this._l10n, {this._viewer});

  final TaskRepository _tasks;
  final AppLocalizations _l10n;
  final tz.Location Function()? _viewer;

  @override
  Future<List<ReminderOccurrence>> occurrencesBetween(
    DateTime fromUtc,
    DateTime toUtc,
  ) async {
    final viewer = _viewer?.call() ?? await TimeZones.device();
    final from = fromUtc.toUtc();
    final to = toUtc.toUtc();
    final result = <ReminderOccurrence>[];
    for (final task in await _tasks.getOpenTasks()) {
      final due = TaskSchedule.dueWall(task);
      if (due == null) continue;
      for (final minutes in task.reminderMinutes) {
        final wall = due.subtract(Duration(minutes: minutes));
        final fireAt = tz.TZDateTime(
          viewer,
          wall.year,
          wall.month,
          wall.day,
          wall.hour,
          wall.minute,
        ).toUtc();
        if (fireAt.isBefore(from) || fireAt.isAfter(to)) continue;
        result.add(
          ReminderOccurrence(
            sourceKey: 'task:${task.id}:$minutes',
            fireAtUtc: fireAt,
            title: task.title,
            body: _body(task, wall),
          ),
        );
      }
    }
    return result;
  }

  String _body(Task task, DateTime fireWall) {
    final date = task.dueDate!;
    final sameDay =
        date.year == fireWall.year &&
        date.month == fireWall.month &&
        date.day == fireWall.day;
    final day = DateTime(date.year, date.month, date.day);
    final minute = task.dueMinute;
    if (minute == null) {
      return sameDay ? _l10n.taskReminderToday : _l10n.taskReminderOn(day);
    }
    final time = day.add(Duration(minutes: minute));
    return sameDay
        ? _l10n.taskReminderAt(time)
        : _l10n.taskReminderOnAt(day, time);
  }
}
