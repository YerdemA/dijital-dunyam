import 'package:dijital_dunyam/features/routines/data/routines_providers.dart';
import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'routines_providers.g.dart';

/// Every routine (alphabetical).
@riverpod
Stream<List<Routine>> routines(Ref ref) =>
    ref.watch(routineRepositoryProvider).watchRoutines();

/// Every check (streaks need the history).
@riverpod
Stream<List<RoutineCheck>> routineChecks(Ref ref) =>
    ref.watch(routineRepositoryProvider).watchChecks();

/// A routine as shown on one day.
typedef RoutineDayEntry = ({
  Routine routine,

  /// Slots of the day (times, or the untimed slot) and whether each is done.
  List<({int slot, bool done})> slots,
  int streak,
  List<({DateTime day, RoutineDayStatus status})> week,

  /// Progress of a flexible routine's week or month; `null` otherwise.
  ({int done, int target, bool met})? goal,
});

/// Routines split into those due on [today] (by their first time; untimed
/// ones last) and the others (alphabetical). A flexible routine whose goal
/// is already met (and not done today) is not due.
({List<RoutineDayEntry> due, List<RoutineDayEntry> other}) routinesOn(
  List<Routine> routines,
  List<RoutineCheck> checks,
  DateTime today,
) {
  final due = <RoutineDayEntry>[];
  final other = <RoutineDayEntry>[];
  // One pass over the history instead of one per routine.
  final checksOf = <String, List<RoutineCheck>>{};
  for (final c in checks) {
    if (c.completedAt != null) (checksOf[c.routineId] ??= []).add(c);
  }
  for (final routine in routines) {
    final byDay = RoutineSchedule.doneByDay(
      routine.id,
      checksOf[routine.id] ?? const [],
    );
    final doneToday = byDay[today] ?? const <int>{};
    final finished = RoutineSchedule.isComplete(routine, doneToday);
    final entry = (
      routine: routine,
      slots: [
        for (final slot in RoutineSchedule.slots(routine))
          (slot: slot, done: finished || doneToday.contains(slot)),
      ],
      streak: RoutineSchedule.streak(routine, byDay, today: today),
      week: RoutineSchedule.week(routine, byDay, today: today),
      goal: routine.frequency.isFlexible
          ? RoutineSchedule.progress(routine, byDay, today)
          : null,
    );
    final rested = (entry.goal?.met ?? false) && !finished;
    (RoutineSchedule.isDue(routine, today) && !rested ? due : other).add(entry);
  }
  int firstTime(RoutineDayEntry e) => e.routine.times.isEmpty
      ? RoutineSchedule.minutesPerDay
      : e.routine.times.first;
  due.sort((a, b) {
    final byTime = firstTime(a).compareTo(firstTime(b));
    return byTime != 0
        ? byTime
        : a.routine.name.toLowerCase().compareTo(b.routine.name.toLowerCase());
  });
  return (due: due, other: other);
}
