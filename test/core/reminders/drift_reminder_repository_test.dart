import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/reminders/data/drift_reminder_repository.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late DriftReminderRepository repo;
  final t0 = DateTime.utc(2026, 12, 1, 9);

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    repo = DriftReminderRepository(db);
  });

  tearDown(() => db.close());

  Future<Reminder> createAt(DateTime now, {DateTime? fireAt}) => withClock(
    Clock.fixed(now),
    () => repo.create(
      sourceType: ReminderSourceType.standalone,
      fireAt: fireAt,
      title: 'Su iç',
    ),
  );

  test('create assigns a UUID, UTC timestamps and is dirty', () async {
    final r = await createAt(t0, fireAt: t0.add(const Duration(hours: 1)));
    expect(r.id, matches(RegExp(r'^[0-9a-f-]{36}$')));
    expect(r.createdAt, t0);
    expect(r.updatedAt, t0);
    expect(r.createdAt.isUtc, isTrue);
    expect(r.fireAt, t0.add(const Duration(hours: 1)));

    final row = await db.select(db.reminders).getSingle();
    expect(row.isDirty, isTrue);
    expect(row.deletedAt, isNull);
    expect(row.userId, isNull);
  });

  test('local fireAt is stored as the same UTC instant', () async {
    final local = DateTime(2026, 12, 1, 10);
    final r = await createAt(t0, fireAt: local);
    expect(r.fireAt, local.toUtc());
    expect((await repo.getById(r.id))!.fireAt, local.toUtc());
  });

  test('update bumps updatedAt and keeps createdAt', () async {
    final r = await createAt(t0);
    final later = t0.add(const Duration(minutes: 5));
    await withClock(
      Clock.fixed(later),
      () => repo.update(r.copyWith(title: 'Yeni')),
    );
    final updated = (await repo.getById(r.id))!;
    expect(updated.title, 'Yeni');
    expect(updated.createdAt, t0);
    expect(updated.updatedAt, later);
  });

  test('delete is soft and restore brings it back', () async {
    final r = await createAt(t0);
    await repo.delete(r.id);
    expect(await repo.getAll(), isEmpty);
    expect(await repo.getById(r.id), isNull);
    final row = await db.select(db.reminders).getSingle();
    expect(row.deletedAt, isNotNull);

    await repo.restore(r.id);
    expect(await repo.getAll(), hasLength(1));
  });

  test('getStandaloneBetween filters by range, type and deletion', () async {
    final inRange = await createAt(t0, fireAt: t0.add(const Duration(days: 1)));
    await createAt(t0, fireAt: t0.add(const Duration(days: 30)));
    await createAt(t0, fireAt: t0.subtract(const Duration(days: 1)));
    final deleted = await createAt(t0, fireAt: t0.add(const Duration(days: 2)));
    await repo.delete(deleted.id);
    await repo.create(
      sourceType: ReminderSourceType.event,
      sourceId: 'e1',
      minutesBefore: 10,
    );

    final result = await repo.getStandaloneBetween(
      t0,
      t0.add(const Duration(days: 14)),
    );
    expect(result.map((r) => r.id), [inRange.id]);
  });

  test('watchAll emits on changes and hides deleted rows', () async {
    final emissions = <int>[];
    final sub = repo.watchAll().listen((list) => emissions.add(list.length));
    await pumpEventQueue();
    final r = await createAt(t0);
    await pumpEventQueue();
    await repo.delete(r.id);
    await pumpEventQueue();
    await sub.cancel();
    expect(emissions, [0, 1, 0]);
  });
}
