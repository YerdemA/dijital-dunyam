import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:timezone/timezone.dart' as tz;

/// Pure date math of the calendar screen. Days are floating dates (UTC
/// midnight of the calendar date), like all-day events.
abstract final class CalendarView {
  /// Weeks shown per month: always six, so the grid height never jumps.
  static const int weeks = 6;

  /// First day of [day]'s month.
  static DateTime monthOf(DateTime day) => DateTime.utc(day.year, day.month);

  /// [month] moved by [delta] months.
  static DateTime addMonths(DateTime month, int delta) =>
      DateTime.utc(month.year, month.month + delta);

  /// Whole months from [from] to [to].
  static int monthsBetween(DateTime from, DateTime to) =>
      (to.year - from.year) * 12 + to.month - from.month;

  /// The 42 days of [month]'s grid, Monday first.
  static List<DateTime> gridDays(DateTime month) {
    final first = monthOf(month);
    final start = first.subtract(Duration(days: first.weekday - 1));
    return [
      for (var i = 0; i < weeks * 7; i++)
        DateTime.utc(start.year, start.month, start.day + i),
    ];
  }

  static DateTime addDays(DateTime day, int delta) =>
      DateTime.utc(day.year, day.month, day.day + delta);

  /// Calendar date of [instant] in [zone].
  static DateTime dayOf(DateTime instant, tz.Location zone) {
    final t = tz.TZDateTime.from(instant, zone);
    return DateTime.utc(t.year, t.month, t.day);
  }

  /// Start of [day] in [zone], as a UTC instant.
  static DateTime startOf(DateTime day, tz.Location zone) =>
      tz.TZDateTime(zone, day.year, day.month, day.day).toUtc();

  /// The days an occurrence covers, as seen in [zone] (an event ending at
  /// midnight does not cover the next day).
  static Iterable<DateTime> daysOf(EventOccurrence o, tz.Location zone) sync* {
    final DateTime first;
    final DateTime last;
    if (o.event.allDay) {
      first = o.start;
      last = o.end;
    } else {
      first = dayOf(o.start, zone);
      final end = o.end.isAfter(o.start)
          ? o.end.subtract(const Duration(microseconds: 1))
          : o.end;
      last = dayOf(end, zone);
    }
    for (var d = first; !d.isAfter(last); d = addDays(d, 1)) {
      yield d;
    }
  }

  /// Groups sorted [occurrences] by the days they cover, keeping order.
  static Map<DateTime, List<EventOccurrence>> byDay(
    Iterable<EventOccurrence> occurrences,
    tz.Location zone,
  ) {
    final result = <DateTime, List<EventOccurrence>>{};
    for (final o in occurrences) {
      for (final day in daysOf(o, zone)) {
        result.putIfAbsent(day, () => []).add(o);
      }
    }
    return result;
  }
}
