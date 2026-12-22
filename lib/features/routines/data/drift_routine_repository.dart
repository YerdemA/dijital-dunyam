import 'dart:convert';

import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/search_filter.dart';
import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/utils/search_text.dart';
import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:dijital_dunyam/features/routines/domain/routine_repository.dart';
import 'package:drift/drift.dart';

/// [RoutineRepository] on Drift.
class DriftRoutineRepository implements RoutineRepository {
  const new(this._db, {this.everyProject = false});

  final AppDatabase _db;

  /// Notifications work on everything the device holds, whichever project
  /// (or the personal space) is open.
  final bool everyProject;

  Expression<bool> _inScope(Expression<String> projectId) =>
      everyProject ? const Constant(true) : _db.inActiveProject(projectId);

  $RoutinesTable get _routines => _db.routines;
  $RoutineLogsTable get _logs => _db.routineLogs;

  SimpleSelectStatement<$RoutinesTable, RoutineRow> _alive() =>
      _db.select(_routines)
        ..where((r) => r.deletedAt.isNull() & _inScope(r.projectId))
        ..orderBy([
          (r) => OrderingTerm.asc(r.name),
          (r) => OrderingTerm.asc(r.id),
        ]);

  SimpleSelectStatement<$RoutinesTable, RoutineRow> _byId(String id) =>
      _db.select(_routines)..where(
        (r) => r.id.equals(id) & r.deletedAt.isNull() & _inScope(r.projectId),
      );

  @override
  Stream<List<Routine>> watchRoutines() =>
      _alive().watch().map((rows) => rows.map(_toRoutine).toList());

  @override
  Stream<List<Routine>> searchRoutines(String query) {
    final where = searchFilter(_routines.searchText, query);
    if (where == null) return Stream.value(const []);
    return (_alive()..where((_) => where)).watch().map(
      (rows) => rows.map(_toRoutine).toList(),
    );
  }

  @override
  Future<List<Routine>> getRoutines() async =>
      (await _alive().get()).map(_toRoutine).toList();

  @override
  Stream<Routine?> watchRoutine(String id) =>
      _byId(id)
          .watchSingleOrNull()
          .map((r) => r == null ? null : _toRoutine(r));

  @override
  Future<Routine?> getRoutine(String id) async {
    final row = await _byId(id).getSingleOrNull();
    return row == null ? null : _toRoutine(row);
  }

  @override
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
  }) async {
    final v = _validate(
      name: name,
      frequency: frequency,
      weekdays: weekdays,
      intervalDays: intervalDays,
      times: times,
      startDate: startDate,
    );
    final now = nowUtc();
    final row = await _db
        .into(_routines)
        .insertReturning(
          RoutinesCompanion.insert(
            name: v.name,
            frequency: frequency,
            weekdays: Value(_weekdayMask(v.weekdays)),
            intervalDays: Value(intervalDays),
            startDate: startDate,
            times: Value(jsonEncode(v.times)),
            remind: Value(remind),
            icon: icon,
            color: Value(color),
            searchText: Value(SearchText.of([v.name])),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    return _toRoutine(row);
  }

  @override
  Future<void> updateRoutine(Routine routine) async {
    final v = _validate(
      name: routine.name,
      frequency: routine.frequency,
      weekdays: routine.weekdays,
      intervalDays: routine.intervalDays,
      times: routine.times,
      startDate: routine.startDate,
    );
    await (_db.update(_routines)..where((r) => r.id.equals(routine.id))).write(
      RoutinesCompanion(
        name: Value(v.name),
        frequency: Value(routine.frequency),
        weekdays: Value(_weekdayMask(v.weekdays)),
        intervalDays: Value(routine.intervalDays),
        startDate: Value(routine.startDate),
        times: Value(jsonEncode(v.times)),
        remind: Value(routine.remind),
        icon: Value(routine.icon),
        color: Value(routine.color),
        searchText: Value(SearchText.of([v.name])),
        updatedAt: Value(nowUtc()),
        isDirty: const Value(true),
      ),
    );
  }

  @override
  Future<void> deleteRoutine(String id) => _setDeleted(id, nowUtc());

  @override
  Future<void> restoreRoutine(String id) => _setDeleted(id, null);

  Future<void> _setDeleted(String id, DateTime? deletedAt) async {
    await (_db.update(_routines)..where((r) => r.id.equals(id))).write(
      RoutinesCompanion(
        deletedAt: Value(deletedAt),
        updatedAt: Value(nowUtc()),
        isDirty: const Value(true),
      ),
    );
  }

  SimpleSelectStatement<$RoutineLogsTable, RoutineLogRow> _checks(
    DateTime? from,
    DateTime? to,
  ) => _db.select(_logs)
    ..where((l) {
      var e = l.deletedAt.isNull();
      if (from != null) e = e & l.day.isBiggerOrEqualValue(from);
      if (to != null) e = e & l.day.isSmallerOrEqualValue(to);
      return e;
    })
    ..orderBy([
      (l) => OrderingTerm.asc(l.day),
      (l) => OrderingTerm.asc(l.slot),
    ]);

  @override
  Stream<List<RoutineCheck>> watchChecks({DateTime? from, DateTime? to}) =>
      _checks(from, to).watch().map((rows) => rows.map(_toCheck).toList());

  @override
  Future<List<RoutineCheck>> getChecks({DateTime? from, DateTime? to}) async =>
      (await _checks(from, to).get()).map(_toCheck).toList();

  @override
  Future<void> setDone(
    String routineId,
    DateTime day,
    int slot, {
    required bool done,
  }) {
    final now = nowUtc();
    return _upsert(
      routineId,
      day,
      slot,
      done
          ? RoutineLogsCompanion(
              completedAt: Value(now),
              snoozedUntil: const Value(null),
            )
          : const RoutineLogsCompanion(completedAt: Value(null)),
    );
  }

  @override
  Future<void> snooze(
    String routineId,
    DateTime day,
    int slot,
    DateTime until,
  ) => _upsert(
    routineId,
    day,
    slot,
    RoutineLogsCompanion(snoozedUntil: Value(until.toUtc())),
  );

  Future<void> _upsert(
    String routineId,
    DateTime day,
    int slot,
    RoutineLogsCompanion changes,
  ) {
    _checkDay(day, 'day');
    _checkSlot(slot);
    final now = nowUtc();
    return _db.transaction(() async {
      final existing =
          await (_db.select(_logs)..where(
                (l) =>
                    l.routineId.equals(routineId) &
                    l.day.equals(day) &
                    l.slot.equals(slot),
              ))
              .getSingleOrNull();
      if (existing == null) {
        await _db
            .into(_logs)
            .insert(
              changes.copyWith(
                routineId: Value(routineId),
                day: Value(day),
                slot: Value(slot),
                createdAt: Value(now),
                updatedAt: Value(now),
              ),
            );
      } else {
        await (_db.update(_logs)..where((l) => l.id.equals(existing.id))).write(
          changes.copyWith(
            deletedAt: const Value(null),
            updatedAt: Value(now),
            isDirty: const Value(true),
          ),
        );
      }
    });
  }

  static ({String name, List<int> weekdays, List<int> times}) _validate({
    required String name,
    required RoutineFrequency frequency,
    required List<int> weekdays,
    required int intervalDays,
    required List<int> times,
    required DateTime startDate,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(name, 'name', 'blank');
    final days = weekdays.toSet().toList()..sort();
    if (days.any((d) => d < DateTime.monday || d > DateTime.sunday)) {
      throw ArgumentError.value(weekdays, 'weekdays');
    }
    if (frequency == RoutineFrequency.weekdays && days.isEmpty) {
      throw ArgumentError.value(weekdays, 'weekdays', 'empty');
    }
    final max = switch (frequency) {
      RoutineFrequency.timesPerWeek => RoutineSchedule.maxPerWeek,
      RoutineFrequency.timesPerMonth => RoutineSchedule.maxPerMonth,
      _ => RoutineSchedule.maxInterval,
    };
    if (intervalDays < 1 || intervalDays > max) {
      throw ArgumentError.value(intervalDays, 'intervalDays');
    }
    final slots = times.toSet().toList()..sort();
    for (final t in slots) {
      _checkSlot(t, allowUntimed: false);
    }
    _checkDay(startDate, 'startDate');
    return (name: trimmed, weekdays: days, times: slots);
  }

  static void _checkSlot(int slot, {bool allowUntimed = true}) {
    final valid =
        (allowUntimed && slot == RoutineSchedule.untimed) ||
        (slot >= 0 && slot < RoutineSchedule.minutesPerDay);
    if (!valid) throw ArgumentError.value(slot, 'slot');
  }

  static void _checkDay(DateTime day, String name) {
    final floating =
        day.isUtc && day == DateTime.utc(day.year, day.month, day.day);
    if (!floating) throw ArgumentError.value(day, name, 'not a floating date');
  }

  static int _weekdayMask(List<int> days) =>
      days.fold(0, (mask, d) => mask | (1 << (d - 1)));

  static RoutineCheck _toCheck(RoutineLogRow row) => RoutineCheck(
    routineId: row.routineId,
    day: _floating(row.day),
    slot: row.slot,
    completedAt: row.completedAt?.toUtc(),
    snoozedUntil: row.snoozedUntil?.toUtc(),
  );

  static Routine _toRoutine(RoutineRow row) => Routine(
    id: row.id,
    name: row.name,
    frequency: row.frequency,
    weekdays: List.unmodifiable([
      for (var d = DateTime.monday; d <= DateTime.sunday; d++)
        if (row.weekdays & (1 << (d - 1)) != 0) d,
    ]),
    intervalDays: row.intervalDays,
    startDate: _floating(row.startDate),
    times: List.unmodifiable(
      (jsonDecode(row.times) as List<dynamic>).cast<int>(),
    ),
    remind: row.remind,
    icon: row.icon,
    color: row.color,
    createdAt: row.createdAt.toUtc(),
    updatedAt: row.updatedAt.toUtc(),
  );

  static DateTime _floating(DateTime stored) {
    final u = stored.toUtc();
    return DateTime.utc(u.year, u.month, u.day);
  }
}
