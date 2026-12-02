import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/notifications/notification_bootstrap.dart';
import 'package:dijital_dunyam/core/notifications/reminder_occurrence.dart';
import 'package:dijital_dunyam/core/utils/time_zones.dart';
import 'package:dijital_dunyam/features/birthdays/data/birthday_reminder_source.dart';
import 'package:dijital_dunyam/features/birthdays/data/drift_person_repository.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  late AppDatabase db;
  late DriftPersonRepository repo;
  late BirthdayReminderSource source;

  setUpAll(TimeZones.initDatabase);

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    repo = DriftPersonRepository(db);
    final istanbul = tz.getLocation('Europe/Istanbul');
    source = BirthdayReminderSource(
      repo,
      appStringsForNotifications(),
      viewer: () => istanbul,
    );
  });

  tearDown(() => db.close());

  Future<List<ReminderOccurrence>> occurrences(DateTime from, DateTime to) =>
      source.occurrencesBetween(from, to);

  final from = DateTime.utc(2026, 12, 2);
  final to = from.add(const Duration(days: 14));

  test('on the day at 09:00 local, with the age', () async {
    final p = await repo.createPerson(
      name: 'Ayşe',
      month: 12,
      day: 10,
      year: 1990,
    );
    final o = (await occurrences(from, to)).single;
    expect(o.fireAtUtc, DateTime.utc(2026, 12, 10, 6));
    expect(o.title, 'Doğum günü: Ayşe');
    expect(o.body, 'Bugün 36 yaşına giriyor');
    expect(o.sourceKey, 'birthday:${p.id}:0');
  });

  test('earlier reminders show the date; no year, no age', () async {
    await repo.createPerson(
      name: 'Ali',
      month: 12,
      day: 12,
      reminderMinutes: [Birthdays.dayBefore, Birthdays.weekBefore],
    );
    final list = await occurrences(from, to)
      ..sort((a, b) => a.fireAtUtc.compareTo(b.fireAtUtc));
    expect(list.map((o) => o.fireAtUtc), [
      DateTime.utc(2026, 12, 5, 6),
      DateTime.utc(2026, 12, 11, 6),
    ]);
    expect(list.map((o) => o.body).toSet(), {'12 Aralık Cumartesi'});
  });

  test('a week-before reminder for a birthday past the window', () async {
    await repo.createPerson(
      name: 'Can',
      month: 12,
      day: 20,
      year: 2000,
      reminderMinutes: [Birthdays.weekBefore],
    );
    final o = (await occurrences(from, to)).single;
    expect(o.fireAtUtc, DateTime.utc(2026, 12, 13, 6));
    expect(o.body, '20 Aralık Pazar, 26 yaşına giriyor');
  });

  test('year end and 29 February', () async {
    await repo.createPerson(name: 'Ocak', month: 1, day: 2);
    await repo.createPerson(name: 'Şubat', month: 2, day: 29, year: 2004);
    final newYear = await occurrences(
      DateTime.utc(2026, 12, 25),
      DateTime.utc(2027, 1, 8),
    );
    expect(newYear.single.fireAtUtc, DateTime.utc(2027, 1, 2, 6));

    final feb = await occurrences(
      DateTime.utc(2027, 2, 20),
      DateTime.utc(2027, 3, 6),
    );
    expect(feb.single.fireAtUtc, DateTime.utc(2027, 2, 28, 6));
    expect(feb.single.body, 'Bugün 23 yaşına giriyor');
  });

  test('deleted people and people without reminders are skipped', () async {
    final p = await repo.createPerson(name: 'Ali', month: 12, day: 10);
    await repo.createPerson(
      name: 'Sessiz',
      month: 12,
      day: 10,
      reminderMinutes: [],
    );
    await repo.deletePerson(p.id);
    expect(await occurrences(from, to), isEmpty);
  });

  test('birth year in the future of the range: nothing before birth', () {
    return withClock(Clock.fixed(DateTime.utc(2026, 12)), () async {
      await repo.createPerson(name: 'Bebek', month: 12, day: 10, year: 2026);
      expect(
        await occurrences(DateTime.utc(2025, 12), DateTime.utc(2025, 12, 15)),
        isEmpty,
      );
      expect(await occurrences(from, to), hasLength(1));
    });
  });
}
