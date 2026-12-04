import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/calendar/domain/event_recurrence.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:timezone/timezone.dart' as tz;

part 'task.freezed.dart';

/// Stored by name — never rename values.
enum TaskPriority { none, low, medium, high }

/// A to-do with an optional due date.
///
/// [dueDate] is a floating date (UTC midnight of the calendar date, like
/// all-day events): the task is due on the same date in every time zone.
/// [dueMinute] is a wall-clock minute of that day (`null` = no time).
/// A repeating task ([rrule], needs a [dueDate]) is never completed: ticking
/// it off moves [dueDate] to the next date of the rule.
@freezed
abstract class Task with _$Task {
  const factory({
    required String id,
    required String title,
    required DateTime createdAt,
    required DateTime updatedAt,
    String? note,
    DateTime? dueDate,
    int? dueMinute,
    @Default(TaskPriority.none) TaskPriority priority,
    String? rrule,

    /// UTC; `null` = open.
    DateTime? completedAt,

    /// Minutes before the due time (or [EventTimes.allDayReminderHour] on
    /// the due date when there is no time); sorted, distinct.
    @Default(<int>[]) List<int> reminderMinutes,
  }) = _Task;
}

/// Pure date rules of tasks.
abstract final class TaskSchedule {
  /// Wall-clock moment the task is due (floating; the reminder hour when
  /// it has no time), or `null` without a due date.
  static DateTime? dueWall(Task task) {
    final date = task.dueDate;
    if (date == null) return null;
    return date.add(
      Duration(minutes: task.dueMinute ?? EventTimes.allDayReminderHour * 60),
    );
  }

  /// [dueWall] placed in [zone], as a UTC instant.
  static DateTime? dueInstant(Task task, tz.Location zone) {
    final wall = dueWall(task);
    if (wall == null) return null;
    return tz.TZDateTime(
      zone,
      wall.year,
      wall.month,
      wall.day,
      wall.hour,
      wall.minute,
    ).toUtc();
  }

  /// Next due date of a repeating task after its current one; `null` when
  /// the task does not repeat or the rule has ended.
  static DateTime? nextDue(Task task) => advance(task)?.dueDate;

  static final RegExp _count = RegExp(r'COUNT=\d+');

  /// [task] moved to its next date. The rule is evaluated from the current
  /// due date, so a `COUNT` is lowered by one (it counts the dates left).
  /// `null` when the task does not repeat or the rule has ended.
  static ({DateTime dueDate, String rrule})? advance(Task task) {
    final date = task.dueDate;
    final rrule = task.rrule;
    if (date == null || rrule == null) return null;
    final rule = EventRecurrence.parse(rrule);
    if (rule == null) return null;
    final count = rule.count;
    if (count != null && count <= 1) return null;
    final next = rule
        .getInstances(start: date, after: date)
        .take(1)
        .firstOrNull;
    if (next == null) return null;
    return (
      dueDate: DateTime.utc(next.year, next.month, next.day),
      rrule: count == null
          ? rrule
          : rrule.replaceFirst(_count, 'COUNT=${count - 1}'),
    );
  }

  /// Open with a due date before [today] (a floating date).
  static bool isOverdue(Task task, DateTime today) =>
      task.completedAt == null &&
      task.dueDate != null &&
      task.dueDate!.isBefore(today);
}

/// Groups of the open task list, in display order.
enum TaskGroup {
  overdue,
  today,
  tomorrow,
  upcoming,
  someday;

  /// Group of an open [task] on [today] (a floating date).
  static TaskGroup of(Task task, DateTime today) {
    final due = task.dueDate;
    if (due == null) return someday;
    if (due.isBefore(today)) return overdue;
    if (due == today) return TaskGroup.today;
    if (due == DateTime.utc(today.year, today.month, today.day + 1)) {
      return tomorrow;
    }
    return upcoming;
  }
}
