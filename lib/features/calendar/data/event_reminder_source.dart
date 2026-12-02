import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/notifications/reminder_occurrence.dart';
import 'package:dijital_dunyam/core/reminders/data/source_reminders.dart';
import 'package:dijital_dunyam/core/utils/time_zones.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/calendar/domain/event_recurrence.dart';
import 'package:dijital_dunyam/features/calendar/domain/event_repository.dart';
import 'package:timezone/timezone.dart' as tz;

/// Notifications for event reminders: each occurrence fires `minutesBefore`
/// its start. All-day occurrences start at [EventTimes.allDayReminderHour]
/// local time on their date (offsets are subtracted on the wall clock, so
/// "1 day before" stays 09:00 across DST changes).
///
/// Deleted events are not returned by the repository, so their reminders
/// never fire; excluded occurrences (EXDATE) are skipped by the recurrence.
class EventReminderSource implements ReminderSource {
  new(this._events, this._l10n, {this._viewer});

  final EventRepository _events;
  final AppLocalizations _l10n;

  /// Zone that places all-day dates on the time line; the device zone by
  /// default.
  final tz.Location Function()? _viewer;

  static const Duration _lead = Duration(
    minutes: SourceReminders.maxMinutesBefore,
  );

  /// All-day occurrences may sit up to a day away from their instant.
  static const Duration _slack = Duration(days: 1);

  @override
  Future<List<ReminderOccurrence>> occurrencesBetween(
    DateTime fromUtc,
    DateTime toUtc,
  ) async {
    final viewer = _viewer?.call() ?? await TimeZones.device();
    final from = fromUtc.toUtc();
    final to = toUtc.toUtc();
    final events = (await _events.getEventsBetween(
      from.subtract(_slack),
      to.add(_lead + _slack),
    )).where((e) => e.reminderMinutes.isNotEmpty);

    final result = <ReminderOccurrence>[];
    for (final o in EventRecurrence.allBetween(
      events,
      from.subtract(_slack),
      to.add(_lead + _slack),
      viewer: viewer,
    )) {
      for (final minutes in o.event.reminderMinutes) {
        final fireAt = _fireAt(o, minutes, viewer);
        if (fireAt.isBefore(from) || fireAt.isAfter(to)) continue;
        result.add(
          ReminderOccurrence(
            sourceKey: 'event:${o.event.id}:$minutes',
            fireAtUtc: fireAt,
            title: o.event.title,
            body: _body(o, fireAt, viewer),
          ),
        );
      }
    }
    return result;
  }

  static DateTime _fireAt(
    EventOccurrence o,
    int minutes,
    tz.Location viewer,
  ) {
    if (!o.event.allDay) {
      return o.start.subtract(Duration(minutes: minutes));
    }
    final wall = DateTime.utc(
      o.start.year,
      o.start.month,
      o.start.day,
      EventTimes.allDayReminderHour,
    ).subtract(Duration(minutes: minutes));
    return tz.TZDateTime(
      viewer,
      wall.year,
      wall.month,
      wall.day,
      wall.hour,
      wall.minute,
    ).toUtc();
  }

  String _body(EventOccurrence o, DateTime fireAtUtc, tz.Location viewer) {
    final fire = tz.TZDateTime.from(fireAtUtc, viewer);
    if (o.event.allDay) {
      final date = o.start; // floating date: its fields are the day
      final sameDay =
          date.year == fire.year &&
          date.month == fire.month &&
          date.day == fire.day;
      return sameDay
          ? _l10n.eventReminderAllDayToday
          : _l10n.eventReminderAllDayOn(_dateOnly(date));
    }
    final start = tz.TZDateTime.from(o.start, viewer);
    final sameDay =
        start.year == fire.year &&
        start.month == fire.month &&
        start.day == fire.day;
    return sameDay
        ? _l10n.eventReminderStartsAt(start)
        : _l10n.eventReminderStartsOn(start, start);
  }

  /// A local [DateTime] with the same calendar fields, for date formatting.
  static DateTime _dateOnly(DateTime floating) =>
      DateTime(floating.year, floating.month, floating.day);
}
