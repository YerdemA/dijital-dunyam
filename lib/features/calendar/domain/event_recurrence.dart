import 'package:dijital_dunyam/core/utils/time_zones.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:flutter/foundation.dart';
import 'package:rrule/rrule.dart';
import 'package:timezone/timezone.dart' as tz;

/// Expands events into occurrences (pure; needs the zone database).
///
/// The `rrule` package works on *floating* wall-clock times (UTC-flagged
/// `DateTime`s). Timed events are converted to wall time in the event's
/// zone, expanded, and converted back per occurrence, so a weekly 09:00
/// meeting stays at 09:00 local after a DST switch. All-day events are
/// floating dates already and are placed in the `viewer` zone.
abstract final class EventRecurrence {
  static final Map<String, RecurrenceRule?> _rules = {};

  /// Parsed rule; `null` (and treated as a single event) when invalid.
  static RecurrenceRule? parse(String rrule) => _rules.putIfAbsent(rrule, () {
    try {
      return RecurrenceRule.fromString(rrule);
    } on Object catch (e) {
      debugPrint('Invalid RRULE "$rrule": $e');
      return null;
    }
  });

  /// Whether [rrule] can be stored.
  static bool isValid(String rrule) => parse(rrule) != null;

  /// Occurrences of [event] that overlap `[fromUtc, toUtc)`, by start.
  ///
  /// [viewer] places all-day dates on the time line (default: device zone).
  static List<EventOccurrence> between(
    Event event,
    DateTime fromUtc,
    DateTime toUtc, {
    tz.Location? viewer,
  }) {
    final zone = event.allDay
        ? (viewer ?? tz.local)
        : TimeZones.location(event.timeZone);
    final from = fromUtc.toUtc();
    final to = toUtc.toUtc();

    DateTime toWall(DateTime utc) {
      final t = tz.TZDateTime.from(utc, zone);
      return DateTime.utc(t.year, t.month, t.day, t.hour, t.minute, t.second);
    }

    DateTime fromWall(DateTime wall) => tz.TZDateTime(
      zone,
      wall.year,
      wall.month,
      wall.day,
      wall.hour,
      wall.minute,
      wall.second,
    ).toUtc();

    final allDayLength = Duration(
      days: event.end.difference(event.start).inDays + 1,
    );
    final timedLength = event.end.difference(event.start);
    final wallStart = event.allDay ? event.start : toWall(event.start);

    // Wall-time window, widened so long occurrences starting earlier and
    // zone offsets cannot drop an overlapping one.
    final wallLength = event.allDay ? allDayLength : timedLength;
    final windowStart = toWall(from).subtract(wallLength + _margin);
    final windowEnd = toWall(to).add(_margin);

    final rule = event.rrule == null ? null : parse(event.rrule!);
    final walls = rule == null
        ? [wallStart]
        : rule
              .getInstances(
                start: wallStart,
                after: windowStart.isAfter(wallStart) ? windowStart : null,
                includeAfter: true,
              )
              .takeWhile((w) => !w.isAfter(windowEnd));

    final excluded = {for (final d in event.exDates) d.toUtc()};
    final result = <EventOccurrence>[];
    for (final wall in walls) {
      final EventOccurrence occurrence;
      final DateTime startUtc;
      final DateTime endUtc;
      if (event.allDay) {
        final lastDay = wall.add(allDayLength - const Duration(days: 1));
        occurrence = EventOccurrence(event: event, start: wall, end: lastDay);
        startUtc = fromWall(wall);
        endUtc = fromWall(wall.add(allDayLength));
      } else {
        startUtc = fromWall(wall);
        endUtc = startUtc.add(timedLength);
        occurrence = EventOccurrence(
          event: event,
          start: startUtc,
          end: endUtc,
        );
      }
      if (excluded.contains(occurrence.start)) continue;
      // Overlap with [from, to); zero-length events count at their start.
      final overlaps =
          startUtc.isBefore(to) &&
          (endUtc.isAfter(from) ||
              (endUtc == startUtc && !startUtc.isBefore(from)));
      if (overlaps) result.add(occurrence);
    }
    return result;
  }

  /// Occurrences of all [events] overlapping `[fromUtc, toUtc)`, by start.
  static List<EventOccurrence> allBetween(
    Iterable<Event> events,
    DateTime fromUtc,
    DateTime toUtc, {
    tz.Location? viewer,
  }) {
    final zone = viewer ?? tz.local;
    DateTime instant(EventOccurrence o) => o.event.allDay
        ? tz.TZDateTime(zone, o.start.year, o.start.month, o.start.day).toUtc()
        : o.start;
    return [for (final e in events) ...between(e, fromUtc, toUtc, viewer: zone)]
      ..sort((a, b) {
        final byStart = instant(a).compareTo(instant(b));
        if (byStart != 0) return byStart;
        // All-day first on the same start, then by title.
        if (a.event.allDay != b.event.allDay) return a.event.allDay ? -1 : 1;
        return a.event.title.compareTo(b.event.title);
      });
  }

  static const Duration _margin = Duration(days: 1);
}
