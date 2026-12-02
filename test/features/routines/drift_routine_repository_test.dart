import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/features/routines/data/drift_routine_repository.dart';
import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late DriftRoutineRepository repo;
  final t0 = DateTime.utc(2026, 12, 2, 9);
  final today = DateTime.utc(2026, 12, 2);

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    repo = DriftRoutineRepository(db);
  });

  tearDown(() => db.close());

  Future<T> at<T>(Future<T> Function() body, [DateTime? time]) =>
      withClock(Clock.fixed(time ?? t0), body);

  test('create: normalized fields round-trip', () async {
    final r = await at(
      () => repo.createRoutine(
        name: ' Spor ',
        startDate: today,
        frequency: RoutineFrequency.weekdays,
        weekdays: [DateTime.friday, DateTime.monday, DateTime.monday],
        times: [1200, 480, 1200],
        icon: RoutineIcon.gym,
        color: RoutineColor.teal,
      ),
    );
    expect(r.name, 'Spor');
    expect(r.weekdays, [DateTime.monday, DateTime.friday]);
    expect(r.times, [480, 1200]);
    expect(r.remind, isTrue);
    expect(r.icon, RoutineIcon.gym);
    expect(r.color, RoutineColor.teal);
    expect(r.startDate, today);
    expect(r.createdAt, t0);
    expect(await repo.getRoutine(r.id), r);
    expect(await repo.watchRoutine(r.id).first, r);
  });

  test('validation', () async {
    Future<void> create({
      String name = 'x',
      RoutineFrequency frequency = RoutineFrequency.daily,
      List<int> weekdays = const [],
      int intervalDays = 1,
      List<int> times = const [],
      DateTime? startDate,
    }) => repo.createRoutine(
      name: name,
      frequency: frequency,
      weekdays: weekdays,
      intervalDays: intervalDays,
      times: times,
      startDate: startDate ?? today,
    );

    expect(() => create(name: '  '), throwsArgumentError);
    expect(
      () => create(frequency: RoutineFrequency.weekdays),
      throwsArgumentError,
    );
    expect(() => create(weekdays: [0]), throwsArgumentError);
    expect(() => create(weekdays: [8]), throwsArgumentError);
    expect(() => create(intervalDays: 0), throwsArgumentError);
    expect(() => create(intervalDays: 366), throwsArgumentError);
    expect(() => create(times: [-1]), throwsArgumentError);
    expect(() => create(times: [1440]), throwsArgumentError);
    expect(
      () => create(startDate: DateTime.utc(2026, 12, 2, 1)),
      throwsArgumentError,
    );
    expect(() => create(startDate: DateTime(2026, 12, 2)), throwsArgumentError);
    expect(await repo.getRoutines(), isEmpty);
  });

  test('update, alphabetical list, delete and restore', () async {
    final b = await repo.createRoutine(name: 'Su iç', startDate: today);
    final a = await repo.createRoutine(name: 'Kitap', startDate: today);
    expect((await repo.getRoutines()).map((r) => r.name), ['Kitap', 'Su iç']);

    await at(
      () => repo.updateRoutine(
        b.copyWith(
          name: 'Su',
          frequency: RoutineFrequency.interval,
          intervalDays: 2,
          times: [600],
          remind: false,
        ),
      ),
      t0.add(const Duration(hours: 1)),
    );
    final edited = (await repo.getRoutine(b.id))!;
    expect(edited.frequency, RoutineFrequency.interval);
    expect(edited.intervalDays, 2);
    expect(edited.times, [600]);
    expect(edited.remind, isFalse);
    expect(edited.updatedAt, t0.add(const Duration(hours: 1)));

    await repo.deleteRoutine(a.id);
    expect((await repo.getRoutines()).map((r) => r.name), ['Su']);
    expect(await repo.getRoutine(a.id), isNull);
    await repo.restoreRoutine(a.id);
    expect(await repo.getRoutines(), hasLength(2));
  });

  test('checks: done, undone, snooze; one row per slot', () async {
    final r = await repo.createRoutine(
      name: 'İlaç',
      startDate: today,
      times: [480, 1200],
    );
    final later = t0.add(const Duration(minutes: 10));

    await repo.snooze(r.id, today, 480, later);
    var checks = await repo.getChecks();
    expect(checks.single.snoozedUntil, later);
    expect(checks.single.completedAt, isNull);

    await at(() => repo.setDone(r.id, today, 480, done: true));
    checks = await repo.getChecks();
    expect(checks.single.completedAt, t0);
    expect(checks.single.snoozedUntil, isNull, reason: 'done clears snooze');

    await repo.setDone(r.id, today, 1200, done: true);
    await repo.setDone(r.id, today, 480, done: false);
    checks = await repo.getChecks();
    expect(checks.map((c) => (c.slot, c.completedAt != null)), [
      (480, false),
      (1200, true),
    ]);
    expect(await db.select(db.routineLogs).get(), hasLength(2));

    expect(
      () => repo.setDone(r.id, today, 1440, done: true),
      throwsArgumentError,
    );
    expect(() => repo.setDone(r.id, t0, 480, done: true), throwsArgumentError);
  });

  test('checks are filtered by day range and watched', () async {
    final r = await repo.createRoutine(name: 'Su', startDate: today);
    DateTime day(int d) => DateTime.utc(2026, 12, d);
    for (final d in [1, 2, 3]) {
      await repo.setDone(r.id, day(d), RoutineSchedule.untimed, done: true);
    }
    final ranged = await repo.getChecks(from: day(2), to: day(3));
    expect(ranged.map((c) => c.day), [day(2), day(3)]);
    expect((await repo.getChecks(to: day(1))).single.day, day(1));

    final stream = repo.watchChecks(from: day(3));
    expect((await stream.first).single.day, day(3));
    await repo.setDone(r.id, day(4), RoutineSchedule.untimed, done: true);
    expect((await stream.first).map((c) => c.day), [day(3), day(4)]);
  });
}
