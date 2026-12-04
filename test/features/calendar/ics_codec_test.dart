import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/utils/time_zones.dart';
import 'package:dijital_dunyam/features/calendar/data/calendar_transfer.dart';
import 'package:dijital_dunyam/features/calendar/data/drift_event_repository.dart';
import 'package:dijital_dunyam/features/calendar/data/ics_codec.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(TimeZones.initDatabase);
  // The transfer test opens two separate in-memory databases on purpose.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late tz.Location istanbul;
  setUpAll(() => istanbul = tz.getLocation('Europe/Istanbul'));

  final t0 = DateTime.utc(2026, 12, 2, 9);

  Event event({
    String id = 'e1',
    String title = 'Toplantı',
    bool allDay = false,
    DateTime? start,
    DateTime? end,
    String timeZone = 'Europe/Istanbul',
    String? rrule,
    List<DateTime> exDates = const [],
    String? note,
    List<int> reminders = const [],
  }) => Event(
    id: id,
    title: title,
    allDay: allDay,
    start: start ?? DateTime.utc(2026, 12, 10, 7),
    end: end ?? DateTime.utc(2026, 12, 10, 8),
    timeZone: timeZone,
    rrule: rrule,
    exDates: exDates,
    note: note,
    reminderMinutes: reminders,
    createdAt: t0,
    updatedAt: t0,
  );

  group('encode', () {
    test('single timed event in UTC, with escaping and alarms', () {
      final text = IcsCodec.encode([
        event(note: 'Oda 3; kat 2, sol\nKahve getir', reminders: [10, 60]),
      ], now: t0);
      expect(text, startsWith('BEGIN:VCALENDAR\r\nVERSION:2.0\r\n'));
      expect(text, endsWith('END:VCALENDAR\r\n'));
      expect(text, contains('UID:e1@sebbo\r\n'));
      expect(text, contains('DTSTAMP:20261202T090000Z\r\n'));
      expect(text, contains('DTSTART:20261210T070000Z\r\n'));
      expect(text, contains('DTEND:20261210T080000Z\r\n'));
      expect(text, contains(r'DESCRIPTION:Oda 3\; kat 2\, sol\nKahve getir'));
      expect(text, contains('TRIGGER:-PT10M\r\n'));
      expect(text, contains('TRIGGER:-PT1H\r\n'));
    });

    test('all-day: dates with an exclusive end; reminders from 09:00', () {
      final text = IcsCodec.encode([
        event(
          allDay: true,
          start: DateTime.utc(2026, 12, 10),
          end: DateTime.utc(2026, 12, 11),
          reminders: [0, 1440],
        ),
      ], now: t0);
      expect(text, contains('DTSTART;VALUE=DATE:20261210\r\n'));
      expect(text, contains('DTEND;VALUE=DATE:20261212\r\n'));
      expect(text, contains('TRIGGER:PT9H\r\n'));
      expect(text, contains('TRIGGER:-PT15H\r\n'));
    });

    test('repeating timed events keep their zone and exceptions', () {
      final text = IcsCodec.encode([
        event(
          rrule: 'RRULE:FREQ=WEEKLY;BYDAY=TH',
          exDates: [DateTime.utc(2026, 12, 17, 7)],
        ),
      ], now: t0);
      expect(
        text,
        contains('DTSTART;TZID=Europe/Istanbul:20261210T100000\r\n'),
      );
      expect(text, contains('RRULE:FREQ=WEEKLY;BYDAY=TH\r\n'));
      expect(text, contains('EXDATE;TZID=Europe/Istanbul:20261217T100000\r\n'));
    });

    test('long lines are folded at 75 octets without splitting letters', () {
      final title = 'Çok uzun başlık ' * 10;
      final text = IcsCodec.encode([event(title: title)], now: t0);
      for (final line in text.split('\r\n')) {
        expect(utf8.encode(line).length, lessThanOrEqualTo(75));
      }
      final decoded = IcsCodec.decode(text, viewer: istanbul);
      expect(decoded.events.single.title, title.trim());
    });
  });

  group('decode', () {
    test('round trip keeps every field', () {
      final original = [
        event(note: r'a, b; c\d', reminders: [0, 10]),
        event(
          id: 'e2',
          title: 'Bayram',
          allDay: true,
          start: DateTime.utc(2027, 3, 20),
          end: DateTime.utc(2027, 3, 22),
          reminders: [1440],
        ),
        event(
          id: 'e3',
          title: 'Ders',
          rrule: 'RRULE:FREQ=WEEKLY;COUNT=10',
          exDates: [DateTime.utc(2026, 12, 17, 7)],
        ),
      ];
      final read = IcsCodec.decode(
        IcsCodec.encode(original, now: t0),
        viewer: istanbul,
      );
      expect(read.skipped, 0);
      final [a, b, c] = read.events;
      expect(a.title, 'Toplantı');
      expect(a.note, r'a, b; c\d');
      expect(a.start, DateTime.utc(2026, 12, 10, 7));
      expect(a.end, DateTime.utc(2026, 12, 10, 8));
      expect(a.reminderMinutes, [0, 10]);
      expect(b.allDay, isTrue);
      expect(b.start, DateTime.utc(2027, 3, 20));
      expect(b.end, DateTime.utc(2027, 3, 22));
      expect(b.reminderMinutes, [1440]);
      expect(c.rrule, 'RRULE:FREQ=WEEKLY;COUNT=10');
      expect(c.timeZone, 'Europe/Istanbul');
      expect(c.exDates, [DateTime.utc(2026, 12, 17, 7)]);
    });

    test('a Google export: folded lines, TZID, alarms, overrides', () {
      const google =
          'BEGIN:VCALENDAR\r\n'
          'PRODID:-//Google Inc//Google Calendar 70.9054//EN\r\n'
          'VERSION:2.0\r\n'
          'BEGIN:VTIMEZONE\r\n'
          'TZID:Europe/Istanbul\r\n'
          'BEGIN:STANDARD\r\n'
          'TZOFFSETFROM:+0300\r\n'
          'TZOFFSETTO:+0300\r\n'
          'DTSTART:19700101T000000\r\n'
          'END:STANDARD\r\n'
          'END:VTIMEZONE\r\n'
          'BEGIN:VEVENT\r\n'
          'DTSTART;TZID=Europe/Istanbul:20261207T093000\r\n'
          'DTEND;TZID=Europe/Istanbul:20261207T103000\r\n'
          'RRULE:FREQ=WEEKLY;BYDAY=MO\r\n'
          'EXDATE;TZID=Europe/Istanbul:20261214T093000,20261221T093000\r\n'
          'UID:abc@google.com\r\n'
          'SUMMARY:Haftalık plan\r\n'
          'DESCRIPTION:Gündem: bütçe ve \r\n'
          ' takvim\r\n'
          'BEGIN:VALARM\r\n'
          'ACTION:DISPLAY\r\n'
          'TRIGGER:-P0DT0H30M0S\r\n'
          'END:VALARM\r\n'
          'END:VEVENT\r\n'
          'BEGIN:VEVENT\r\n'
          'DTSTART;TZID=Europe/Istanbul:20261228T110000\r\n'
          'DTEND;TZID=Europe/Istanbul:20261228T120000\r\n'
          'RECURRENCE-ID;TZID=Europe/Istanbul:20261228T093000\r\n'
          'UID:abc@google.com\r\n'
          'SUMMARY:Haftalık plan (kaydırıldı)\r\n'
          'END:VEVENT\r\n'
          'BEGIN:VEVENT\r\n'
          'DTSTART;VALUE=DATE:20270101\r\n'
          'DTEND;VALUE=DATE:20270102\r\n'
          'SUMMARY:Yılbaşı\r\n'
          'END:VEVENT\r\n'
          'BEGIN:VEVENT\r\n'
          'DTSTART:20270105T080000Z\r\n'
          'DURATION:PT45M\r\n'
          'STATUS:CANCELLED\r\n'
          'SUMMARY:İptal\r\n'
          'END:VEVENT\r\n'
          'END:VCALENDAR\r\n';
      final read = IcsCodec.decode(google, viewer: istanbul);
      expect(read.skipped, 2);
      final [plan, newYear] = read.events;
      expect(plan.title, 'Haftalık plan');
      expect(plan.note, 'Gündem: bütçe ve takvim');
      expect(plan.start, DateTime.utc(2026, 12, 7, 6, 30));
      expect(plan.end, DateTime.utc(2026, 12, 7, 7, 30));
      expect(plan.rrule, 'RRULE:FREQ=WEEKLY;BYDAY=MO');
      expect(plan.exDates, [
        DateTime.utc(2026, 12, 14, 6, 30),
        DateTime.utc(2026, 12, 21, 6, 30),
      ]);
      expect(plan.reminderMinutes, [30]);
      expect(newYear.allDay, isTrue);
      expect(newYear.start, DateTime.utc(2027));
      expect(newYear.end, DateTime.utc(2027));
    });

    test('Outlook zones and floating times use the device zone', () {
      const outlook =
          'BEGIN:VCALENDAR\n'
          'BEGIN:VEVENT\n'
          'DTSTART;TZID="Turkey Standard Time":20261210T140000\n'
          'DTEND;TZID="Turkey Standard Time":20261210T150000\n'
          'SUMMARY:Müşteri\n'
          'END:VEVENT\n'
          'BEGIN:VEVENT\n'
          'DTSTART:20261211T080000\n'
          'SUMMARY:Kahvaltı\n'
          'END:VEVENT\n'
          'END:VCALENDAR\n';
      final read = IcsCodec.decode(outlook, viewer: istanbul);
      final [customer, breakfast] = read.events;
      expect(customer.start, DateTime.utc(2026, 12, 10, 11));
      expect(customer.timeZone, 'Europe/Istanbul');
      expect(breakfast.start, DateTime.utc(2026, 12, 11, 5));
      expect(breakfast.end, breakfast.start);
    });

    test('not a calendar', () {
      expect(
        () => IcsCodec.decode('{"format": "backup"}'),
        throwsA(isA<IcsFormatException>()),
      );
    });
  });

  group('CalendarTransfer', () {
    late AppDatabase db;
    late DriftEventRepository repo;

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

    test(
      'export then import elsewhere; importing twice adds nothing',
      () async {
        await repo.createEvent(
          title: 'Toplantı',
          allDay: false,
          start: DateTime.utc(2026, 12, 10, 7),
          end: DateTime.utc(2026, 12, 10, 8),
          timeZone: 'Europe/Istanbul',
          reminderMinutes: [10],
        );
        final series = await repo.createEvent(
          title: 'Ders',
          allDay: false,
          start: DateTime.utc(2026, 12, 7, 6),
          end: DateTime.utc(2026, 12, 7, 7),
          timeZone: 'Europe/Istanbul',
          rrule: 'RRULE:FREQ=WEEKLY',
        );
        await repo.excludeOccurrence(series.id, DateTime.utc(2026, 12, 14, 6));

        final exported = await withClock(
          Clock.fixed(t0),
          () => CalendarTransfer(repo).export(),
        );
        expect(exported.count, 2);

        final other = AppDatabase(
          DatabaseConnection(
            NativeDatabase.memory(),
            closeStreamsSynchronously: true,
          ),
        );
        addTearDown(other.close);
        final otherRepo = DriftEventRepository(other);
        final transfer = CalendarTransfer(otherRepo);
        final first = await transfer.import(exported.bytes, viewer: istanbul);
        expect(first.added, 2);
        expect(first.duplicates, 0);
        final events = await otherRepo.getEventsBetween(
          DateTime.utc(2026),
          DateTime.utc(2028),
        );
        final ders = events.firstWhere((e) => e.title == 'Ders');
        expect(ders.rrule, 'RRULE:FREQ=WEEKLY');
        expect(ders.exDates, [DateTime.utc(2026, 12, 14, 6)]);
        expect(
          events.firstWhere((e) => e.title == 'Toplantı').reminderMinutes,
          [10],
        );

        final second = await transfer.import(exported.bytes, viewer: istanbul);
        expect(second.added, 0);
        expect(second.duplicates, 2);
      },
    );
  });
}
