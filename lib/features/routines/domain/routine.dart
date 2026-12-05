import 'package:freezed_annotation/freezed_annotation.dart';

part 'routine.freezed.dart';

/// How often a routine is due.
enum RoutineFrequency {
  /// Every day.
  daily,

  /// On the chosen [Routine.weekdays].
  weekdays,

  /// Every [Routine.intervalDays] days, counted from [Routine.startDate].
  interval,

  /// [Routine.intervalDays] times a week (Monday–Sunday), on any days.
  timesPerWeek,

  /// [Routine.intervalDays] times a calendar month, on any days.
  timesPerMonth;

  /// A goal per week or month instead of fixed days.
  bool get isFlexible => this == timesPerWeek || this == timesPerMonth;
}

/// Icon of a routine (mapped to a glyph in the presentation layer).
enum RoutineIcon {
  check,
  water,
  run,
  gym,
  walk,
  book,
  study,
  meditate,
  sleep,
  pill,
  food,
  clean,
  plant,
  music,
}

/// Color of a routine; `null` = the routines accent.
enum RoutineColor { blue, teal, green, yellow, orange, red, pink, purple }

/// A habit done on a schedule, optionally at fixed times of day.
@freezed
abstract class Routine with _$Routine {
  const factory({
    required String id,
    required String name,
    required RoutineFrequency frequency,

    /// First day it is due (floating date: UTC midnight); anchors
    /// [RoutineFrequency.interval].
    required DateTime startDate,
    required DateTime createdAt,
    required DateTime updatedAt,

    /// [DateTime.monday]..[DateTime.sunday], sorted; used by
    /// [RoutineFrequency.weekdays].
    @Default(<int>[]) List<int> weekdays,

    /// Used by [RoutineFrequency.interval] (1–[RoutineSchedule.maxInterval]).
    @Default(1) int intervalDays,

    /// Wall-clock times (minutes after midnight, device zone), sorted and
    /// distinct. Empty = once a day at no particular time (no notification).
    @Default(<int>[]) List<int> times,

    /// Notify at each of [times].
    @Default(true) bool remind,
    @Default(RoutineIcon.check) RoutineIcon icon,
    RoutineColor? color,
  }) = _Routine;
}

/// A routine slot of one day marked done (and/or snoozed).
@freezed
abstract class RoutineCheck with _$RoutineCheck {
  const factory({
    required String routineId,

    /// Floating date of the slot.
    required DateTime day,

    /// Minute of day, or [RoutineSchedule.untimed].
    required int slot,

    /// `null` = not done (e.g. only snoozed, or unchecked again).
    DateTime? completedAt,

    /// The slot's notification was snoozed until this instant (UTC).
    DateTime? snoozedUntil,
  }) = _RoutineCheck;
}

/// Status of a routine on one day.
enum RoutineDayStatus {
  /// Not a day it is due.
  notDue,

  /// Every slot done.
  done,

  /// Some slots done (a past day).
  partial,

  /// Nothing done (a past day).
  missed,

  /// Today, not finished yet.
  pending,
}

/// Schedule arithmetic on floating dates (UTC midnight of a calendar date).
abstract final class RoutineSchedule {
  /// The single slot of a routine without [Routine.times].
  static const int untimed = -1;

  static const int maxInterval = 365;

  /// Largest goal of [RoutineFrequency.timesPerWeek] / `timesPerMonth`.
  static const int maxPerWeek = 7;
  static const int maxPerMonth = 31;
  static const int minutesPerDay = 24 * 60;

  /// Whether [routine] is due on [day].
  static bool isDue(Routine routine, DateTime day) {
    if (day.isBefore(routine.startDate)) return false;
    return switch (routine.frequency) {
      // Offered every day; the goal decides how many are needed.
      RoutineFrequency.daily ||
      RoutineFrequency.timesPerWeek ||
      RoutineFrequency.timesPerMonth => true,
      RoutineFrequency.weekdays => routine.weekdays.contains(day.weekday),
      RoutineFrequency.interval =>
        _daysBetween(routine.startDate, day) % routine.intervalDays == 0,
    };
  }

  /// Slots of a due day: its times, or [untimed].
  static List<int> slots(Routine routine) =>
      routine.times.isEmpty ? const [untimed] : routine.times;

  /// Whether the [done] slots finish a day of [routine].
  ///
  /// A day also counts when it has as many done slots as the routine has
  /// now, so editing the times does not rewrite past days.
  static bool isComplete(Routine routine, Set<int> done) {
    final slots = RoutineSchedule.slots(routine);
    return done.containsAll(slots) || done.length >= slots.length;
  }

  /// Done slots per day of [routineId].
  static Map<DateTime, Set<int>> doneByDay(
    String routineId,
    Iterable<RoutineCheck> checks,
  ) {
    final result = <DateTime, Set<int>>{};
    for (final c in checks) {
      if (c.routineId != routineId || c.completedAt == null) continue;
      result.putIfAbsent(c.day, () => {}).add(c.slot);
    }
    return result;
  }

  /// Status of [routine] on [day] seen from [today].
  static RoutineDayStatus statusOn(
    Routine routine,
    DateTime day,
    Map<DateTime, Set<int>> doneByDay, {
    required DateTime today,
  }) {
    if (!isDue(routine, day)) return RoutineDayStatus.notDue;
    final done = doneByDay[day] ?? const <int>{};
    if (isComplete(routine, done)) return RoutineDayStatus.done;
    if (routine.frequency.isFlexible) {
      // No single day is required: a day without it is never "missed",
      // and once the goal is met today is not pending either.
      if (day.isBefore(today) || progress(routine, doneByDay, today).met) {
        return RoutineDayStatus.notDue;
      }
      return RoutineDayStatus.pending;
    }
    if (!day.isBefore(today)) return RoutineDayStatus.pending;
    return done.isEmpty ? RoutineDayStatus.missed : RoutineDayStatus.partial;
  }

  /// Consecutive finished due days up to [today]. Days it is not due do not
  /// break the streak; neither does an unfinished today.
  static int streak(
    Routine routine,
    Map<DateTime, Set<int>> doneByDay, {
    required DateTime today,
  }) {
    if (routine.frequency.isFlexible) {
      return _periodStreak(routine, doneByDay, today: today);
    }
    var count = 0;
    for (
      var day = today;
      !day.isBefore(routine.startDate);
      day = addDays(day, -1)
    ) {
      switch (statusOn(routine, day, doneByDay, today: today)) {
        case RoutineDayStatus.done:
          count++;
        case RoutineDayStatus.notDue || RoutineDayStatus.pending:
          break;
        case RoutineDayStatus.partial || RoutineDayStatus.missed:
          return count;
      }
    }
    return count;
  }

  /// Status of the 7 days ending with [today], oldest first.
  static List<({DateTime day, RoutineDayStatus status})> week(
    Routine routine,
    Map<DateTime, Set<int>> doneByDay, {
    required DateTime today,
  }) => [
    for (var i = 6; i >= 0; i--)
      if (addDays(today, -i) case final day)
        (day: day, status: statusOn(routine, day, doneByDay, today: today)),
  ];

  /// First day of the week or month of a flexible [routine] holding [day].
  static DateTime periodStart(Routine routine, DateTime day) =>
      routine.frequency == RoutineFrequency.timesPerMonth
      ? DateTime.utc(day.year, day.month)
      : addDays(day, -(day.weekday - DateTime.monday));

  /// Day after the period holding [day].
  static DateTime periodEnd(Routine routine, DateTime day) =>
      routine.frequency == RoutineFrequency.timesPerMonth
      ? DateTime.utc(day.year, day.month + 1)
      : addDays(periodStart(routine, day), DateTime.daysPerWeek);

  /// Finished days in the period of [day] (up to [day]) against the goal.
  static ({int done, int target, bool met}) progress(
    Routine routine,
    Map<DateTime, Set<int>> doneByDay,
    DateTime day,
  ) {
    final target = routine.intervalDays;
    var done = 0;
    for (
      var d = periodStart(routine, day);
      !d.isAfter(day);
      d = addDays(d, 1)
    ) {
      if (d.isBefore(routine.startDate)) continue;
      if (isComplete(routine, doneByDay[d] ?? const {})) done++;
    }
    return (done: done, target: target, met: done >= target);
  }

  /// Whether to remind of a flexible [routine] on [day]: the goal is not
  /// met yet and the days left (with [day]) can still reach it.
  static bool needsReminder(
    Routine routine,
    Map<DateTime, Set<int>> doneByDay,
    DateTime day,
  ) {
    final p = progress(routine, doneByDay, day);
    if (p.met) return false;
    final daysLeft = _daysBetween(day, periodEnd(routine, day));
    return daysLeft >= p.target - p.done;
  }

  /// Consecutive periods whose goal was met; the running period counts
  /// once met and does not break the streak before it ends.
  static int _periodStreak(
    Routine routine,
    Map<DateTime, Set<int>> doneByDay, {
    required DateTime today,
  }) {
    var count = 0;
    var day = today;
    while (!day.isBefore(periodStart(routine, routine.startDate))) {
      final met = progress(routine, doneByDay, day).met;
      if (met) {
        count++;
      } else if (day != today) {
        break;
      }
      day = addDays(periodStart(routine, day), -1);
    }
    return count;
  }

  static DateTime addDays(DateTime day, int delta) =>
      DateTime.utc(day.year, day.month, day.day + delta);

  static int _daysBetween(DateTime from, DateTime to) =>
      (to.difference(from).inHours / 24).round();
}
