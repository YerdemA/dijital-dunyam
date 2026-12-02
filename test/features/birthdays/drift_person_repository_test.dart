import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder.dart';
import 'package:dijital_dunyam/features/birthdays/data/drift_person_repository.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late DriftPersonRepository repo;
  final t0 = DateTime.utc(2026, 12, 2, 9);

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    repo = DriftPersonRepository(db);
  });

  tearDown(() => db.close());

  Future<T> at<T>(Future<T> Function() body) =>
      withClock(Clock.fixed(t0), body);

  test('create: trimmed name, default on-the-day reminder', () async {
    final p = await at(
      () => repo.createPerson(name: ' Ayşe ', month: 3, day: 8, year: 1990),
    );
    expect(p.name, 'Ayşe');
    expect(p.year, 1990);
    expect(p.reminderMinutes, [Birthdays.onTheDay]);
    expect(p.createdAt, t0);
    expect(await repo.getPerson(p.id), p);
    expect(await repo.watchPerson(p.id).first, p);
    final rows = await db.select(db.reminders).get();
    expect(rows.single.sourceType, ReminderSourceType.birthday);
    expect(rows.single.sourceId, p.id);
  });

  test('validation', () async {
    expect(
      () => repo.createPerson(name: ' ', month: 1, day: 1),
      throwsArgumentError,
    );
    expect(
      () => repo.createPerson(name: 'x', month: 4, day: 31),
      throwsArgumentError,
    );
    expect(
      () => repo.createPerson(name: 'x', month: 2, day: 29, year: 2023),
      throwsArgumentError,
    );
    expect(
      () =>
          at(() => repo.createPerson(name: 'x', month: 1, day: 1, year: 2027)),
      throwsArgumentError,
    );
    expect(
      () =>
          repo.createPerson(name: 'x', month: 1, day: 1, reminderMinutes: [-1]),
      throwsArgumentError,
    );
    final leap = await repo.createPerson(name: 'Şubat', month: 2, day: 29);
    expect(leap.day, 29);
  });

  test('people are listed by name; update replaces reminders', () async {
    final b = await repo.createPerson(name: 'Burak', month: 5, day: 1);
    await repo.createPerson(name: 'Ali', month: 6, day: 2);
    expect((await repo.getPeople()).map((p) => p.name), ['Ali', 'Burak']);

    await repo.updatePerson(
      b.copyWith(
        name: 'Burak Y.',
        year: 1985,
        reminderMinutes: [Birthdays.weekBefore, Birthdays.dayBefore],
      ),
    );
    final updated = (await repo.getPerson(b.id))!;
    expect(updated.name, 'Burak Y.');
    expect(updated.year, 1985);
    expect(updated.reminderMinutes, [
      Birthdays.dayBefore,
      Birthdays.weekBefore,
    ]);
    expect((await repo.watchPeople().first).map((p) => p.name), [
      'Ali',
      'Burak Y.',
    ]);
  });

  test('delete and restore', () async {
    final p = await repo.createPerson(name: 'Ali', month: 6, day: 2);
    await repo.deletePerson(p.id);
    expect(await repo.getPeople(), isEmpty);
    expect(await repo.getPerson(p.id), isNull);
    await repo.restorePerson(p.id);
    expect((await repo.getPerson(p.id))!.reminderMinutes, [0]);
  });
}
