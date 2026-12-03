import 'package:dijital_dunyam/features/routines/domain/routine.dart';

/// Routines and their daily checks. Routine results are filtered
/// `deletedAt IS NULL`.
abstract interface class RoutineRepository {
  /// Alphabetical.
  Stream<List<Routine>> watchRoutines();

  Future<List<Routine>> getRoutines();

  Stream<Routine?> watchRoutine(String id);

  Future<Routine?> getRoutine(String id);

  /// Routines whose name matches every term of [query] (alphabetical; empty
  /// for a blank query).
  Stream<List<Routine>> searchRoutines(String query);

  /// Throws [ArgumentError] for a blank name, weekdays outside 1–7 (or none
  /// with [RoutineFrequency.weekdays]), an interval outside
  /// 1–[RoutineSchedule.maxInterval], a time outside the day or a
  /// [startDate] that is not a floating date. Weekdays and times are sorted
  /// and made distinct.
  Future<Routine> createRoutine({
    required String name,
    required DateTime startDate,
    RoutineFrequency frequency = RoutineFrequency.daily,
    List<int> weekdays = const [],
    int intervalDays = 1,
    List<int> times = const [],
    bool remind = true,
    RoutineIcon icon = RoutineIcon.check,
    RoutineColor? color,
  });

  /// Writes every field (same validation).
  Future<void> updateRoutine(Routine routine);

  Future<void> deleteRoutine(String id);

  Future<void> restoreRoutine(String id);

  /// Checks of every routine with a day in `[from, to]` (floating dates,
  /// either end open when `null`).
  Stream<List<RoutineCheck>> watchChecks({DateTime? from, DateTime? to});

  Future<List<RoutineCheck>> getChecks({DateTime? from, DateTime? to});

  /// Marks a slot done (clearing its snooze) or not done.
  Future<void> setDone(
    String routineId,
    DateTime day,
    int slot, {
    required bool done,
  });

  /// Snoozes a slot's notification until [until].
  Future<void> snooze(String routineId, DateTime day, int slot, DateTime until);
}
