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
}
