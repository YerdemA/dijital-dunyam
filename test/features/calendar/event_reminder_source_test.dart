import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/notifications/notification_bootstrap.dart';
import 'package:dijital_dunyam/core/notifications/reminder_occurrence.dart';
import 'package:dijital_dunyam/core/utils/time_zones.dart';
import 'package:dijital_dunyam/features/calendar/data/drift_event_repository.dart';
import 'package:dijital_dunyam/features/calendar/data/event_reminder_source.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  late AppDatabase db;
  late DriftEventRepository repo;
  late EventReminderSource source;
  late tz.Location viewer;

  setUpAll(TimeZones.initDatabase);

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    repo = DriftEventRepository(db);
    viewer = tz.getLocation('Europe/Istanbul'); // UTC+3, no DST
    source = EventReminderSource(
      repo,
      appStringsForNotifications(),
      viewer: () => viewer,
    );
  });

  tearDown(() => db.close());

  final from = DateTime.utc(2026, 12, 2);
  final to = from.add(const Duration(days: 14));

  Future<List<ReminderOccurrence>> occurrences([DateTime? f, DateTime? t]) =>
      source.occurrencesBetween(f ?? from, t ?? to);

  Future<void> timed({
    String title = 'Toplantı',
    DateTime? start,
    String? rrule,
    List<int> reminders = const [0],
    String zone = 'Europe/Istanbul',
  }) async {
    final s = start ?? DateTime.utc(2026, 12, 10, 7); // 10:00 Istanbul
    await repo.createEvent(
      title: title,
      allDay: false,
      start: s,
      end: s.add(const Duration(hours: 1)),
      timeZone: zone,
      rrule: rrule,
      reminderMinutes: reminders,
    );
  }

  test('timed event: fires minutesBefore the start, one per offset', () async {
    await timed(reminders: [0, 60, 1440]);
    final list = await occurrences()
      ..sort((a, b) => a.fireAtUtc.compareTo(b.fireAtUtc));
    expect(list.map((o) => o.fireAtUtc), [
      DateTime.utc(2026, 12, 9, 7),
      DateTime.utc(2026, 12, 10, 6),
      DateTime.utc(2026, 12, 10, 7),
    ]);
    expect(list.map((o) => o.title).toSet(), {'Toplantı'});
    expect(list.last.body, '10:00 başlıyor');
    expect(list.first.body, '10 Aralık Perşembe 10:00 başlıyor');
    expect(
      list.map((o) => o.id).toSet(),
      hasLength(3),
      reason: 'distinct notification ids',
    );
  });

  test('events without reminders produce nothing', () async {
    await timed(reminders: []);
    expect(await occurrences(), isEmpty);
  });

  test('only fire times inside the range; lead looks past it', () async {
    // Starts after the window, but its 1-week reminder falls inside.
    await timed(start: DateTime.utc(2026, 12, 20, 7), reminders: [0, 10080]);
    final list = await occurrences();
    expect(list.single.fireAtUtc, DateTime.utc(2026, 12, 13, 7));
    // Started before the window: nothing.
    await timed(start: DateTime.utc(2026, 12, 1, 7));
    expect(await occurrences(), hasLength(1));
  });

  test('recurring: every occurrence, excluded ones skipped', () async {
    await timed(
      start: DateTime.utc(2026, 11, 2, 7),
      rrule: 'RRULE:FREQ=WEEKLY;BYDAY=MO',
    );
    final event = (await repo.getEventsBetween(from, to)).single;
    await repo.excludeOccurrence(event.id, DateTime.utc(2026, 12, 7, 7));
    final list = await occurrences();
    expect(list.map((o) => o.fireAtUtc), [DateTime.utc(2026, 12, 14, 7)]);
  });

  test('all-day: 09:00 on the day (viewer zone), wall-clock offsets', () async {
    final day = DateTime.utc(2026, 12, 31);
    await repo.createEvent(
      title: 'Yılbaşı',
      allDay: true,
      start: day,
      end: day,
      reminderMinutes: [0, 1440],
    );
    final list = await occurrences(from, DateTime.utc(2027, 1, 5))
      ..sort((a, b) => a.fireAtUtc.compareTo(b.fireAtUtc));
    expect(list.map((o) => o.fireAtUtc), [
      DateTime.utc(2026, 12, 30, 6),
      DateTime.utc(2026, 12, 31, 6),
    ]);
    expect(list.last.body, 'Bugün, tüm gün');
    expect(list.first.body, '31 Aralık Perşembe, tüm gün');
  });

  test('all-day across DST: "1 day before" stays 09:00', () async {
    viewer = tz.getLocation('Europe/Berlin'); // DST starts 2027-03-28
    final day = DateTime.utc(2027, 3, 29);
    await repo.createEvent(
      title: 'x',
      allDay: true,
      start: day,
      end: day,
      reminderMinutes: [0, 1440],
    );
    final list = await occurrences(
      DateTime.utc(2027, 3, 20),
      DateTime.utc(2027, 4),
    )..sort((a, b) => a.fireAtUtc.compareTo(b.fireAtUtc));
    expect(list.map((o) => o.fireAtUtc), [
      DateTime.utc(2027, 3, 28, 7), // 09:00 CEST
      DateTime.utc(2027, 3, 29, 7),
    ]);
  });

  test('deleted events never fire; restore brings them back', () async {
    await timed();
    final event = (await repo.getEventsBetween(from, to)).single;
    await repo.deleteEvent(event.id);
    expect(await occurrences(), isEmpty);
    await repo.restoreEvent(event.id);
    expect(await occurrences(), hasLength(1));
  });
}
