import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder.dart';
import 'package:dijital_dunyam/core/utils/time_zones.dart';
import 'package:dijital_dunyam/features/calendar/data/drift_event_repository.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late DriftEventRepository repo;
  final t0 = DateTime.utc(2026, 12, 2, 9);

  setUpAll(TimeZones.initDatabase);

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    repo = DriftEventRepository(db);
  });

  tearDown(() => db.close());

  Future<T> at<T>(int minutes, Future<T> Function() body) =>
      withClock(Clock.fixed(t0.add(Duration(minutes: minutes))), body);

  Future<Event> meeting({
    DateTime? start,
    String? rrule,
    List<int> reminders = const [],
  }) {
    final s = start ?? DateTime.utc(2026, 12, 10, 7);
    return repo.createEvent(
      title: ' Toplantı ',
      allDay: false,
      start: s,
      end: s.add(const Duration(hours: 1)),
      timeZone: 'Europe/Istanbul',
      rrule: rrule,
      reminderMinutes: reminders,
    );
  }

  Future<List<ReminderRow>> reminderRows() => db.select(db.reminders).get();

  test('create stores fields; reminders are normalized', () async {
    final e = await at(
      0,
      () =>
          meeting(rrule: 'RRULE:FREQ=WEEKLY;BYDAY=TH', reminders: [30, 10, 30]),
    );
    expect(e.title, 'Toplantı');
    expect(e.allDay, isFalse);
    expect(e.timeZone, 'Europe/Istanbul');
    expect(e.reminderMinutes, [10, 30]);
    expect(e.createdAt, t0);
    expect(await repo.getEvent(e.id), e);
    expect(await repo.watchEvent(e.id).first, e);

    final rows = await reminderRows();
    expect(rows.map((r) => r.sourceType).toSet(), {ReminderSourceType.event});
    expect(rows.map((r) => r.sourceId).toSet(), {e.id});
  });

  test('time zone defaults to the device zone', () async {
    final e = await repo.createEvent(
      title: 'x',
      allDay: false,
      start: t0,
      end: t0,
    );
    expect(e.timeZone, TimeZones.localName);
  });

  test('validation', () async {
    Future<Event> create({
      String title = 'x',
      bool allDay = false,
      DateTime? start,
      DateTime? end,
      String? rrule,
      List<int> reminders = const [],
    }) => repo.createEvent(
      title: title,
      allDay: allDay,
      start: start ?? t0,
      end: end ?? t0,
      rrule: rrule,
      reminderMinutes: reminders,
    );

    expect(() => create(title: '  '), throwsArgumentError);
    expect(
      () => create(end: t0.subtract(const Duration(minutes: 1))),
      throwsArgumentError,
    );
    expect(() => create(allDay: true), throwsArgumentError, reason: '09:00');
    expect(() => create(rrule: 'RRULE:FREQ=NEVER'), throwsArgumentError);
    expect(() => create(reminders: [-5]), throwsArgumentError);

    final day = DateTime.utc(2026, 12, 31);
    final holiday = await create(allDay: true, start: day, end: day);
    expect(holiday.start, day);
  });

  test('update rewrites fields and diffs the reminders', () async {
    final e = await meeting(reminders: [10, 60]);
    final before = await reminderRows();
    final kept = before.singleWhere((r) => r.minutesBefore == 10);

    await at(
      5,
      () => repo.updateEvent(
        e.copyWith(
          title: 'Proje',
          color: EventColor.green,
          note: 'not',
          reminderMinutes: [10, 1440],
        ),
      ),
    );

    final updated = (await repo.getEvent(e.id))!;
    expect(updated.title, 'Proje');
    expect(updated.color, EventColor.green);
    expect(updated.reminderMinutes, [10, 1440]);
    expect(updated.updatedAt, t0.add(const Duration(minutes: 5)));

    final rows = await reminderRows();
    expect(rows, hasLength(3), reason: '60 soft-deleted, 1440 added');
    expect(rows.singleWhere((r) => r.id == kept.id).deletedAt, isNull);
    expect(rows.singleWhere((r) => r.minutesBefore == 60).deletedAt, isNotNull);
  });

  test('between: nearby single events and every recurring one', () async {
    final inside = await meeting(start: DateTime.utc(2026, 12, 10, 7));
    await meeting(start: DateTime.utc(2027, 3, 1, 7)); // far away
    final weekly = await meeting(
      start: DateTime.utc(2025, 1, 2, 7),
      rrule: 'RRULE:FREQ=WEEKLY',
    );
    final day = DateTime.utc(2026, 12, 31);
    final holiday = await repo.createEvent(
      title: 'Yılbaşı',
      allDay: true,
      start: day,
      end: day,
    );

    final found = await repo.getEventsBetween(
      DateTime.utc(2026, 12),
      DateTime.utc(2027),
    );
    expect(found.map((e) => e.id).toSet(), {inside.id, weekly.id, holiday.id});
    expect(
      (await repo
              .watchEventsBetween(DateTime.utc(2026, 12), DateTime.utc(2027))
              .first)
          .length,
      3,
    );
  });

  test('exclude / include an occurrence', () async {
    final e = await meeting(rrule: 'RRULE:FREQ=DAILY');
    final second = DateTime.utc(2026, 12, 11, 7);
    await repo.excludeOccurrence(e.id, second);
    await repo.excludeOccurrence(e.id, DateTime.utc(2026, 12, 13, 7));
    expect((await repo.getEvent(e.id))!.exDates, [
      second,
      DateTime.utc(2026, 12, 13, 7),
    ]);
    await repo.includeOccurrence(e.id, second);
    expect((await repo.getEvent(e.id))!.exDates, [
      DateTime.utc(2026, 12, 13, 7),
    ]);
  });

  test('delete hides the event (reminders kept); restore', () async {
    final e = await meeting(reminders: [10]);
    await repo.deleteEvent(e.id);
    expect(await repo.getEvent(e.id), isNull);
    expect(
      await repo.getEventsBetween(DateTime.utc(2026), DateTime.utc(2027)),
      isEmpty,
    );
    final row = await (db.select(
      db.events,
    )..where((x) => x.id.equals(e.id))).getSingle();
    expect(row.deletedAt, isNotNull);
    expect(row.isDirty, isTrue);
    expect((await reminderRows()).single.deletedAt, isNull);

    await repo.restoreEvent(e.id);
    expect((await repo.getEvent(e.id))!.reminderMinutes, [10]);
  });
}
