import 'package:dijital_dunyam/core/utils/time_zones.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  setUpAll(TimeZones.initDatabase);

  final created = DateTime.utc(2026);

  EventOccurrence occ({
    required bool allDay,
    required DateTime start,
    required DateTime end,
  }) {
    final event = Event(
      id: 'e',
      title: 't',
      allDay: allDay,
      start: start,
      end: end,
      timeZone: 'Europe/Istanbul',
      createdAt: created,
      updatedAt: created,
    );
    return EventOccurrence(event: event, start: start, end: end);
  }

  test('grid: 42 days, Monday first, covering the month', () {
    final days = CalendarView.gridDays(DateTime.utc(2026, 12));
    expect(days, hasLength(42));
    expect(days.first, DateTime.utc(2026, 11, 30)); // Monday
    expect(days.first.weekday, DateTime.monday);
    expect(days.last, DateTime.utc(2027, 1, 10));
    expect(days, contains(DateTime.utc(2026, 12, 31)));

    // A month starting on Monday starts the grid itself.
    expect(
      CalendarView.gridDays(DateTime.utc(2027, 2)).first,
      DateTime.utc(2027, 2),
    );
  });

  test('month arithmetic', () {
    final dec = DateTime.utc(2026, 12);
    expect(CalendarView.addMonths(dec, 1), DateTime.utc(2027));
    expect(CalendarView.addMonths(dec, -12), DateTime.utc(2025, 12));
    expect(CalendarView.monthsBetween(dec, DateTime.utc(2027, 3)), 3);
    expect(CalendarView.monthsBetween(dec, DateTime.utc(2026, 10)), -2);
    expect(
      CalendarView.addDays(DateTime.utc(2026, 12, 31), 1),
      DateTime.utc(2027),
    );
  });

  test('days of an occurrence in the viewer zone', () {
    final istanbul = tz.getLocation('Europe/Istanbul'); // UTC+3

    // 22:00-01:00 UTC = 01:00-04:00 local on the 11th.
    final late = occ(
      allDay: false,
      start: DateTime.utc(2026, 12, 10, 22),
      end: DateTime.utc(2026, 12, 11, 1),
    );
    expect(CalendarView.daysOf(late, istanbul), [DateTime.utc(2026, 12, 11)]);

    // 23:00 local to midnight: the next day is not covered.
    final toMidnight = occ(
      allDay: false,
      start: DateTime.utc(2026, 12, 10, 20),
      end: DateTime.utc(2026, 12, 10, 21),
    );
    expect(CalendarView.daysOf(toMidnight, istanbul), [
      DateTime.utc(2026, 12, 10),
    ]);

    // Overnight: both days.
    final overnight = occ(
      allDay: false,
      start: DateTime.utc(2026, 12, 10, 18),
      end: DateTime.utc(2026, 12, 11, 6),
    );
    expect(CalendarView.daysOf(overnight, istanbul), [
      DateTime.utc(2026, 12, 10),
      DateTime.utc(2026, 12, 11),
    ]);

    // All-day spans are inclusive and zone independent.
    final trip = occ(
      allDay: true,
      start: DateTime.utc(2026, 12, 30),
      end: DateTime.utc(2027, 1, 2),
    );
    expect(CalendarView.daysOf(trip, istanbul), hasLength(4));
  });

  test('byDay keeps the given order per day', () {
    final a = occ(
      allDay: true,
      start: DateTime.utc(2026, 12, 10),
      end: DateTime.utc(2026, 12, 11),
    );
    final b = occ(
      allDay: false,
      start: DateTime.utc(2026, 12, 10, 9),
      end: DateTime.utc(2026, 12, 10, 10),
    );
    final map = CalendarView.byDay([a, b], tz.UTC);
    expect(map[DateTime.utc(2026, 12, 10)], [a, b]);
    expect(map[DateTime.utc(2026, 12, 11)], [a]);
  });
  group('week and day pages', () {
    test('a week starts on Monday and pages move by seven days', () {
      final thursday = DateTime.utc(2026, 12, 31);
      expect(CalendarView.weekOf(thursday), DateTime.utc(2026, 12, 28));
      final days = CalendarView.pageDays(CalendarMode.week, thursday);
      expect(days, hasLength(7));
      expect(days.first, DateTime.utc(2026, 12, 28));
      expect(days.last, DateTime.utc(2027, 1, 3));
      final start = CalendarView.pageStart(CalendarMode.week, thursday);
      final next = CalendarView.addPages(CalendarMode.week, start, 1);
      expect(next, DateTime.utc(2027, 1, 4));
      expect(CalendarView.pagesBetween(CalendarMode.week, start, next), 1);
      expect(
        CalendarView.pagesBetween(
          CalendarMode.week,
          next,
          CalendarView.addPages(CalendarMode.week, next, -3),
        ),
        -3,
      );
    });

    test('day pages and the month whose grid covers a page', () {
      final day = DateTime.utc(2026, 12, 31);
      expect(CalendarView.pageDays(CalendarMode.day, day), [day]);
      expect(
        CalendarView.addPages(CalendarMode.day, day, 1),
        DateTime.utc(2027),
      );
      // The week 28 Dec – 3 Jan lies in January's grid.
      final week = CalendarView.pageStart(CalendarMode.week, day);
      final month = CalendarView.monthCovering(CalendarMode.week, week);
      expect(month, DateTime.utc(2027));
      expect(
        CalendarView.gridDays(month),
        containsAll(CalendarView.pageDays(CalendarMode.week, week)),
      );
    });

    test('stored mode names', () {
      expect(CalendarMode.parse('week'), CalendarMode.week);
      expect(CalendarMode.parse('year'), isNull);
      expect(CalendarMode.parse(null), isNull);
    });
  });

  group('time grid layout', () {
    final day = DateTime.utc(2026, 12, 10);
    DateTime at(int hour, [int minute = 0, int dayOffset = 0]) =>
        DateTime.utc(2026, 12, 10 + dayOffset, hour, minute);

    List<TimedBlock<(DateTime, DateTime)>> layout(
      List<(DateTime, DateTime)> items, {
      tz.Location? zone,
    }) => CalendarView.layoutDay(
      day,
      items,
      start: (i) => i.$1,
      end: (i) => i.$2,
      zone: zone ?? tz.UTC,
    );

    test('separate items get the full width', () {
      final blocks = layout([(at(9), at(10)), (at(10), at(11))]);
      expect(blocks.map((b) => (b.startMinute, b.endMinute)), [
        (540, 600),
        (600, 660),
      ]);
      expect(blocks.every((b) => b.column == 0 && b.columns == 1), isTrue);
    });

    test('overlapping items share the width; a free column is reused', () {
      final blocks = layout([
        (at(9), at(12)),
        (at(10), at(11)),
        (at(11), at(13)),
        (at(14), at(15)),
      ]);
      final byStart = {for (final b in blocks) b.startMinute: b};
      expect(byStart[540]!.column, 0);
      expect(byStart[600]!.column, 1);
      // 11:00 starts when the 10:00 item ends: its column is free again.
      expect(byStart[660]!.column, 1);
      for (final m in [540, 600, 660]) {
        expect(byStart[m]!.columns, 2);
      }
      // A later item is a group of its own.
      expect(byStart[840]!.columns, 1);
    });

    test('items crossing midnight are clipped to the day', () {
      final blocks = layout([
        (at(22, 0, -1), at(2)),
        (at(23), at(1, 0, 1)),
        (at(9, 0, -1), at(10, 0, -1)),
      ]);
      expect(blocks, hasLength(2));
      final first = blocks.firstWhere((b) => b.startMinute == 0);
      expect(first.endMinute, 120);
      expect(first.continuesBefore, isTrue);
      expect(first.continuesAfter, isFalse);
      final last = blocks.firstWhere((b) => b.startMinute == 23 * 60);
      expect(last.endMinute, CalendarView.dayMinutes);
      expect(last.continuesAfter, isTrue);
    });

    test('short and zero-length items are laid out at least 30 min long', () {
      final blocks = layout([(at(9), at(9)), (at(9, 15), at(9, 20))]);
      expect(blocks, hasLength(2));
      expect(blocks.first.layoutEnd - blocks.first.startMinute, 30);
      // 09:15 overlaps the 30 minutes drawn for the 09:00 item.
      expect(blocks.every((b) => b.columns == 2), isTrue);
    });

    test('minutes follow the viewer zone', () {
      final istanbul = tz.getLocation('Europe/Istanbul');
      // 07:00 UTC = 10:00 in Istanbul.
      final blocks = layout([(at(7), at(8))], zone: istanbul);
      expect(blocks.single.startMinute, 600);
      expect(blocks.single.endMinute, 660);
    });
  });
}
