import 'package:freezed_annotation/freezed_annotation.dart';

part 'event.freezed.dart';

/// Color category of an event; `null` on an event = the calendar accent.
/// Stored by name — never rename values without a migration.
enum EventColor { blue, teal, green, yellow, orange, red, pink, purple }

/// A calendar event, single or recurring.
///
/// Time representation:
/// * timed events — [start] / [end] are UTC instants; recurrence is
///   anchored to the wall clock in [timeZone] (09:00 stays 09:00 across DST).
/// * all-day events — [start] / [end] are *floating dates*: UTC midnight of
///   the calendar date, [end] being the last day (inclusive). They show on
///   the same date in every time zone.
@freezed
abstract class Event with _$Event {
  const factory({
    required String id,
    required String title,
    required bool allDay,
    required DateTime start,
    required DateTime end,

    /// IANA zone the event was created in (e.g. `Europe/Istanbul`).
    required String timeZone,
    required DateTime createdAt,
    required DateTime updatedAt,

    /// RFC 5545 rule (`RRULE:FREQ=WEEKLY;BYDAY=MO`), `null` = single event.
    String? rrule,

    /// Occurrence starts removed from the series ("delete only this"), in
    /// the same representation as [start].
    @Default(<DateTime>[]) List<DateTime> exDates,
    EventColor? color,
    String? note,

    /// Minutes before each occurrence; sorted, distinct. For all-day events
    /// they count back from [EventTimes.allDayReminderHour] on the day.
    @Default(<int>[]) List<int> reminderMinutes,
  }) = _Event;
}

/// One concrete occurrence of an [Event] (same time representation).
@freezed
abstract class EventOccurrence with _$EventOccurrence {
  const factory({
    required Event event,
    required DateTime start,
    required DateTime end,
  }) = _EventOccurrence;
}

/// Shared time rules of events.
abstract final class EventTimes {
  /// Reminders of all-day events (and birthdays) fire at this local hour.
  static const int allDayReminderHour = 9;

  /// Floating date (UTC midnight) of a wall-clock [date].
  static DateTime floatingDate(DateTime date) =>
      DateTime.utc(date.year, date.month, date.day);

  /// Whether [value] is a floating date.
  static bool isFloatingDate(DateTime value) =>
      value.isUtc &&
      value.hour == 0 &&
      value.minute == 0 &&
      value.second == 0 &&
      value.millisecond == 0 &&
      value.microsecond == 0;
}
