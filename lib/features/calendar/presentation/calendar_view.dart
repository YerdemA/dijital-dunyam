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

  /// Monday of [day]'s week.
  static DateTime weekOf(DateTime day) => addDays(day, 1 - day.weekday);

  /// The days a [mode] page starting at [anchor] shows.
  static List<DateTime> pageDays(CalendarMode mode, DateTime anchor) =>
      switch (mode) {
        CalendarMode.month => gridDays(anchor),
        CalendarMode.week => [
          for (var i = 0; i < 7; i++) addDays(weekOf(anchor), i),
        ],
        CalendarMode.day => [anchor],
      };

  /// First day (or month) of the [mode] page holding [day].
  static DateTime pageStart(CalendarMode mode, DateTime day) => switch (mode) {
    CalendarMode.month => monthOf(day),
    CalendarMode.week => weekOf(day),
    CalendarMode.day => day,
  };

  /// [start] (a [pageStart]) moved by [delta] pages.
  static DateTime addPages(CalendarMode mode, DateTime start, int delta) =>
      switch (mode) {
        CalendarMode.month => addMonths(start, delta),
        CalendarMode.week => addDays(start, delta * 7),
        CalendarMode.day => addDays(start, delta),
      };

  /// Whole pages from [from] to [to] (both [pageStart]s).
  static int pagesBetween(CalendarMode mode, DateTime from, DateTime to) =>
      switch (mode) {
        CalendarMode.month => monthsBetween(from, to),
        CalendarMode.week => to.difference(from).inDays ~/ 7,
        CalendarMode.day => to.difference(from).inDays,
      };

  /// The month whose grid (and providers) covers the whole week or day
  /// starting at [start]: the month of its last day.
  static DateTime monthCovering(CalendarMode mode, DateTime start) =>
      monthOf(pageDays(mode, start).last);

  /// Minutes in a day of the time grid.
  static const int dayMinutes = 24 * 60;

  /// Shortest block height in minutes; shorter (and zero-length) items are
  /// laid out as if this long so that their titles fit.
  static const int minBlockMinutes = 30;

  /// Minute of [day] at which [instant] falls in [zone], clamped to the day
  /// (before the day = 0, after it = [dayMinutes]).
  static int minuteOf(DateTime instant, DateTime day, tz.Location zone) {
    final local = dayOf(instant, zone);
    if (local.isBefore(day)) return 0;
    if (local.isAfter(day)) return dayMinutes;
    final t = tz.TZDateTime.from(instant, zone);
    return t.hour * 60 + t.minute;
  }

  /// Lays out the timed [items] of [day] side by side: items that overlap
  /// share the width of their group, each in the first free column.
  static List<TimedBlock<T>> layoutDay<T>(
    DateTime day,
    Iterable<T> items, {
    required DateTime Function(T) start,
    required DateTime Function(T) end,
    required tz.Location zone,
  }) {
    final placed =
        <TimedBlock<T>>[
          for (final item in items)
            if (start(item).isBefore(startOf(addDays(day, 1), zone)) &&
                (end(item).isAfter(startOf(day, zone)) ||
                    (end(item) == start(item) &&
                        !start(item).isBefore(startOf(day, zone)))))
              TimedBlock._(
                item,
                minuteOf(start(item), day, zone),
                minuteOf(end(item), day, zone),
                continuesBefore: start(item).isBefore(startOf(day, zone)),
                continuesAfter: end(item)
                    .isAfter(startOf(addDays(day, 1), zone)),
              ),
        ]..sort((a, b) {
          final byStart = a.startMinute.compareTo(b.startMinute);
          return byStart != 0 ? byStart : b.endMinute.compareTo(a.endMinute);
        });

    final result = <TimedBlock<T>>[];
    var group = <TimedBlock<T>>[];
    var columnEnds = <int>[];
    var groupEnd = -1;

    void closeGroup() {
      for (final b in group) {
        result.add(b._withColumns(columnEnds.length));
      }
      group = [];
      columnEnds = [];
    }

    for (final block in placed) {
      if (block.startMinute >= groupEnd) closeGroup();
      final visibleEnd = block.layoutEnd;
      var column = columnEnds.indexWhere((e) => e <= block.startMinute);
      if (column == -1) {
        column = columnEnds.length;
        columnEnds.add(visibleEnd);
      } else {
        columnEnds[column] = visibleEnd;
      }
      group.add(block._inColumn(column));
      if (visibleEnd > groupEnd) groupEnd = visibleEnd;
    }
    closeGroup();
    return result;
  }
}

/// Month grid, week or day time grid.
enum CalendarMode {
  month,
  week,
  day;

  /// Stored name back to a mode; `null` when unknown.
  static CalendarMode? parse(String? name) {
    for (final mode in values) {
      if (mode.name == name) return mode;
    }
    return null;
  }
}

/// One item placed on a day of the time grid.
class TimedBlock<T> {
  const new _(
    this.item,
    this.startMinute,
    this.endMinute, {
    required this.continuesBefore,
    required this.continuesAfter,
    this.column = 0,
    this.columns = 1,
  });

  final T item;

  /// Minutes from the start of the day, clamped to the day.
  final int startMinute;
  final int endMinute;

  /// Started on an earlier day / ends on a later one.
  final bool continuesBefore;
  final bool continuesAfter;

  /// Column within its overlap group, out of [columns].
  final int column;
  final int columns;

  /// End used for layout and drawing: at least [CalendarView.minBlockMinutes]
  /// after the start (but within the day).
  int get layoutEnd => [
    endMinute,
    startMinute + CalendarView.minBlockMinutes,
  ].reduce((a, b) => a > b ? a : b).clamp(0, CalendarView.dayMinutes);

  TimedBlock<T> _inColumn(int column) => TimedBlock._(
    item,
    startMinute,
    endMinute,
    continuesBefore: continuesBefore,
    continuesAfter: continuesAfter,
    column: column,
  );

  TimedBlock<T> _withColumns(int columns) => TimedBlock._(
    item,
    startMinute,
    endMinute,
    continuesBefore: continuesBefore,
    continuesAfter: continuesAfter,
    column: column,
    columns: columns,
  );
}
