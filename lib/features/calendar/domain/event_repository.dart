import 'package:dijital_dunyam/features/calendar/domain/event.dart';

/// Calendar events. Results are filtered `deletedAt IS NULL` and carry their
/// [Event.reminderMinutes] (stored in the shared reminders table).
abstract interface class EventRepository {
  /// Events that can have an occurrence in `[fromUtc, toUtc)`: every
  /// recurring event plus single events near the range (expand with
  /// `EventRecurrence` for the exact occurrences).
  Stream<List<Event>> watchEventsBetween(DateTime fromUtc, DateTime toUtc);

  Future<List<Event>> getEventsBetween(DateTime fromUtc, DateTime toUtc);

  Stream<Event?> watchEvent(String id);

  Future<Event?> getEvent(String id);

  /// Events (whole series) whose title or note matches every term of
  /// [query], latest start first; empty for a blank query.
  Stream<List<Event>> searchEvents(String query);

  /// Throws [ArgumentError] for a blank title, an end before the start,
  /// all-day bounds that are not floating dates, an invalid [rrule] or a
  /// negative reminder. [timeZone] defaults to the device zone.
  Future<Event> createEvent({
    required String title,
    required bool allDay,
    required DateTime start,
    required DateTime end,
    String? timeZone,
    String? rrule,
    EventColor? color,
    String? note,
    List<int> reminderMinutes = const [],
  });

  /// Writes every field and replaces the reminders (same validation).
  Future<void> updateEvent(Event event);

  /// "Delete only this occurrence" of a recurring event.
  Future<void> excludeOccurrence(String eventId, DateTime occurrenceStart);

  /// Undo of [excludeOccurrence].
  Future<void> includeOccurrence(String eventId, DateTime occurrenceStart);

  Future<void> deleteEvent(String id);

  Future<void> restoreEvent(String id);
}
