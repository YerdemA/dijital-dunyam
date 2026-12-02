import 'package:dijital_dunyam/core/utils/time_zones.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/calendar/domain/event_recurrence.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  late tz.Location istanbul;
  late tz.Location newYork;

  setUpAll(() {
    TimeZones.initDatabase();
    istanbul = tz.getLocation('Europe/Istanbul');
    newYork = tz.getLocation('America/New_York');
  });

  final created = DateTime.utc(2026);

  Event timed({
    required DateTime start,
    Duration length = const Duration(hours: 1),
    String zone = 'Europe/Berlin',
    String? rrule,
    List<DateTime> exDates = const [],
    String title = 'e',
  }) => Event(
    id: title,
    title: title,
    allDay: false,
    start: start,
    end: start.add(length),
    timeZone: zone,
    rrule: rrule,
    exDates: exDates,
    createdAt: created,
    updatedAt: created,
  );

  Event allDay({
    required DateTime first,
    DateTime? last,
    String? rrule,
    String title = 'a',
  }) => Event(
    id: title,
    title: title,
    allDay: true,
    start: first,
    end: last ?? first,
    timeZone: 'Europe/Istanbul',
    rrule: rrule,
    createdAt: created,
    updatedAt: created,
  );

  List<DateTime> starts(
    Event e,
    DateTime from,
    DateTime to, {
    tz.Location? viewer,
  }) => [
    for (final o in EventRecurrence.between(e, from, to, viewer: viewer))
      o.start,
  ];

  group('single events', () {
    final e = timed(start: DateTime.utc(2026, 5, 10, 8));

    test('inside, overlapping and outside the range', () {
      expect(starts(e, DateTime.utc(2026, 5, 10), DateTime.utc(2026, 5, 11)), [
        DateTime.utc(2026, 5, 10, 8),
      ]);
      // Range starts in the middle of the event.
      expect(
        starts(e, DateTime.utc(2026, 5, 10, 8, 30), DateTime.utc(2026, 5, 11)),
        hasLength(1),
      );
      // Range ends exactly at the start (half-open).
      expect(
        starts(e, DateTime.utc(2026, 5, 9), DateTime.utc(2026, 5, 10, 8)),
        isEmpty,
      );
      // Range starts exactly at the end.
      expect(
        starts(e, DateTime.utc(2026, 5, 10, 9), DateTime.utc(2026, 5, 11)),
        isEmpty,
      );
    });

    test('zero-length events count at their start', () {
      final point = timed(
        start: DateTime.utc(2026, 5, 10, 8),
        length: Duration.zero,
      );
      expect(
        starts(point, DateTime.utc(2026, 5, 10, 8), DateTime.utc(2026, 5, 11)),
        hasLength(1),
      );
    });

    test('an invalid rule is treated as a single event', () {
      final broken = timed(
        start: DateTime.utc(2026, 5, 10, 8),
        rrule: 'RRULE:FREQ=SOMETIMES',
      );
      expect(EventRecurrence.isValid('RRULE:FREQ=SOMETIMES'), isFalse);
      expect(starts(broken, DateTime.utc(2026, 5), DateTime.utc(2026, 6)), [
        DateTime.utc(2026, 5, 10, 8),
      ]);
    });
  });

  group('recurring timed events', () {
    test('weekly 09:00 Berlin stays 09:00 local across the DST switch', () {
      // 2026-03-23 (Mon) 09:00 CET = 08:00 UTC; DST starts 2026-03-29.
      final weekly = timed(
        start: DateTime.utc(2026, 3, 23, 8),
        rrule: 'RRULE:FREQ=WEEKLY;BYDAY=MO',
      );
      expect(
        starts(weekly, DateTime.utc(2026, 3, 20), DateTime.utc(2026, 4, 7)),
        [
          DateTime.utc(2026, 3, 23, 8), // CET (+1)
          DateTime.utc(2026, 3, 30, 7), // CEST (+2)
          DateTime.utc(2026, 4, 6, 7),
        ],
      );
    });

    test('several weekdays and an interval', () {
      // Mon 2026-06-01 10:00 Istanbul (+3, no DST) = 07:00 UTC.
      final e = timed(
        start: DateTime.utc(2026, 6, 1, 7),
        zone: 'Europe/Istanbul',
        rrule: 'RRULE:FREQ=WEEKLY;INTERVAL=2;BYDAY=MO,WE',
      );
      expect(starts(e, DateTime.utc(2026, 6), DateTime.utc(2026, 6, 20)), [
        DateTime.utc(2026, 6, 1, 7),
        DateTime.utc(2026, 6, 3, 7),
        DateTime.utc(2026, 6, 15, 7),
        DateTime.utc(2026, 6, 17, 7),
      ]);
    });

    test('COUNT is counted from the series start, not the range', () {
      final e = timed(
        start: DateTime.utc(2026, 6, 1, 7),
        rrule: 'RRULE:FREQ=DAILY;COUNT=5',
      );
      expect(starts(e, DateTime.utc(2026, 6, 4), DateTime.utc(2026, 7)), [
        DateTime.utc(2026, 6, 4, 7),
        DateTime.utc(2026, 6, 5, 7),
      ]);
    });

    test('UNTIL ends the series (inclusive)', () {
      final e = timed(
        start: DateTime.utc(2026, 6, 1, 7),
        zone: 'UTC',
        rrule: 'RRULE:FREQ=DAILY;UNTIL=20260603T070000Z',
      );
      expect(starts(e, DateTime.utc(2026, 6), DateTime.utc(2026, 7)), [
        DateTime.utc(2026, 6, 1, 7),
        DateTime.utc(2026, 6, 2, 7),
        DateTime.utc(2026, 6, 3, 7),
      ]);
    });

    test('monthly on the 31st skips shorter months (RFC 5545)', () {
      final e = timed(
        start: DateTime.utc(2026, 1, 31, 9),
        zone: 'UTC',
        rrule: 'RRULE:FREQ=MONTHLY',
      );
      expect(
        starts(
          e,
          DateTime.utc(2026),
          DateTime.utc(2026, 6),
        ).map((d) => d.month),
        [1, 3, 5],
      );
    });

    test('an excluded occurrence is skipped', () {
      final e = timed(
        start: DateTime.utc(2026, 6, 1, 7),
        rrule: 'RRULE:FREQ=DAILY;COUNT=3',
        exDates: [DateTime.utc(2026, 6, 2, 7)],
      );
      expect(starts(e, DateTime.utc(2026, 6), DateTime.utc(2026, 7)), [
        DateTime.utc(2026, 6, 1, 7),
        DateTime.utc(2026, 6, 3, 7),
      ]);
    });

    test('a long-running series is expanded only inside the range', () {
      final e = timed(
        start: DateTime.utc(2020, 1, 1, 7),
        rrule: 'RRULE:FREQ=DAILY',
      );
      expect(
        starts(e, DateTime.utc(2026, 6), DateTime.utc(2026, 6, 3)),
        hasLength(2),
      );
    });

    test('a time skipped by DST moves forward instead of disappearing', () {
      // 02:30 does not exist in Berlin on 2026-03-29.
      final e = timed(
        start: DateTime.utc(2026, 3, 28, 1, 30), // 02:30 CET
        rrule: 'RRULE:FREQ=DAILY;COUNT=3',
      );
      expect(
        starts(e, DateTime.utc(2026, 3, 27), DateTime.utc(2026, 4)),
        hasLength(3),
      );
    });
  });

  group('all-day events', () {
    test('stay on their date in every zone', () {
      final e = allDay(first: DateTime.utc(2026, 7, 4));
      for (final viewer in [istanbul, newYork]) {
        final local = tz.TZDateTime(viewer, 2026, 7, 4);
        final occurrences = EventRecurrence.between(
          e,
          local.toUtc(),
          local.add(const Duration(days: 1)).toUtc(),
          viewer: viewer,
        );
        expect(occurrences.single.start, DateTime.utc(2026, 7, 4));
      }
    });

    test('a multi-day event overlaps each of its days', () {
      final e = allDay(
        first: DateTime.utc(2026, 7, 4),
        last: DateTime.utc(2026, 7, 6),
      );
      List<EventOccurrence> on(int day) {
        final local = tz.TZDateTime(istanbul, 2026, 7, day);
        return EventRecurrence.between(
          e,
          local.toUtc(),
          local.add(const Duration(days: 1)).toUtc(),
          viewer: istanbul,
        );
      }

      expect(on(3), isEmpty);
      expect(on(4).single.end, DateTime.utc(2026, 7, 6));
      expect(on(6), hasLength(1));
      expect(on(7), isEmpty);
    });

    test('yearly on 29 Feb only in leap years (RFC 5545)', () {
      final e = allDay(
        first: DateTime.utc(2024, 2, 29),
        rrule: 'RRULE:FREQ=YEARLY',
      );
      expect(
        starts(e, DateTime.utc(2024), DateTime.utc(2033), viewer: istanbul),
        [
          DateTime.utc(2024, 2, 29),
          DateTime.utc(2028, 2, 29),
          DateTime.utc(2032, 2, 29),
        ],
      );
    });
  });

  test('allBetween sorts by start, all-day first on the same day', () {
    final morning = timed(
      start: DateTime.utc(2026, 7, 4, 6),
      zone: 'Europe/Istanbul',
      title: 'sabah',
    );
    final holiday = allDay(first: DateTime.utc(2026, 7, 4), title: 'tatil');
    final earlier = timed(
      start: DateTime.utc(2026, 7, 3, 6),
      zone: 'Europe/Istanbul',
      title: 'dün',
    );
    final all = EventRecurrence.allBetween(
      [morning, holiday, earlier],
      DateTime.utc(2026, 7),
      DateTime.utc(2026, 8),
      viewer: istanbul,
    );
    expect(all.map((o) => o.event.title), ['dün', 'tatil', 'sabah']);
  });
}
