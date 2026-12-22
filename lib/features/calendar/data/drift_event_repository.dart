import 'dart:convert';

import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/search_filter.dart';
import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/reminders/data/source_reminders.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder.dart';
import 'package:dijital_dunyam/core/utils/search_text.dart';
import 'package:dijital_dunyam/core/utils/time_zones.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/calendar/domain/event_recurrence.dart';
import 'package:dijital_dunyam/features/calendar/domain/event_repository.dart';
import 'package:drift/drift.dart';

/// [EventRepository] on Drift.
class DriftEventRepository implements EventRepository {
  new(this._db, {this.everyProject = false})
    : _reminders = SourceReminders(_db, ReminderSourceType.event);

  final AppDatabase _db;

  /// Notifications work on everything the device holds, whichever project
  /// (or the personal space) is open.
  final bool everyProject;

  Expression<bool> _inScope(Expression<String> projectId) =>
      everyProject ? const Constant(true) : _db.inActiveProject(projectId);
  final SourceReminders _reminders;

  $EventsTable get _events => _db.events;

  /// Single events are matched with this slack so all-day floating dates
  /// are found from any time zone (offsets are below 15 h).
  static const Duration _slack = Duration(days: 2);

  SimpleSelectStatement<$EventsTable, EventRow> _between(
    DateTime fromUtc,
    DateTime toUtc,
  ) {
    final from = fromUtc.toUtc().subtract(_slack);
    final to = toUtc.toUtc().add(_slack);
    return _db.select(_events)
      ..where(
        (e) =>
            e.deletedAt.isNull() &
            _inScope(e.projectId) &
            (e.rrule.isNotNull() |
                (e.startAt.isSmallerThanValue(to) &
                    e.endAt.isBiggerOrEqualValue(from))),
      )
      ..orderBy([(e) => OrderingTerm.asc(e.startAt)]);
  }

  SimpleSelectStatement<$EventsTable, EventRow> _byId(String id) =>
      _db.select(_events)..where(
        (e) => e.id.equals(id) & e.deletedAt.isNull() & _inScope(e.projectId),
      );

  @override
  Stream<List<Event>> watchEventsBetween(DateTime fromUtc, DateTime toUtc) =>
      _between(fromUtc, toUtc).watch().asyncMap(_toEvents);

  @override
  Future<List<Event>> getEventsBetween(
    DateTime fromUtc,
    DateTime toUtc,
  ) async => await _toEvents(await _between(fromUtc, toUtc).get());

  @override
  Stream<List<Event>> searchEvents(String query) {
    final where = searchFilter(_events.searchText, query);
    if (where == null) return Stream.value(const []);
    return (_db.select(_events)
          ..where((e) => e.deletedAt.isNull() & _inScope(e.projectId) & where)
          ..orderBy([
            (e) => OrderingTerm.desc(e.startAt),
            (e) => OrderingTerm.asc(e.id),
          ]))
        .watch()
        .asyncMap(_toEvents);
  }

  @override
  Stream<Event?> watchEvent(String id) => _byId(id)
      .watchSingleOrNull()
      .asyncMap(
        (row) async => row == null ? null : (await _toEvents([row])).single,
      );

  @override
  Future<Event?> getEvent(String id) async {
    final row = await _byId(id).getSingleOrNull();
    return row == null ? null : (await _toEvents([row])).single;
  }

  @override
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
  }) {
    final checked = _validate(
      title: title,
      allDay: allDay,
      start: start,
      end: end,
      rrule: rrule,
    );
    final minutes = SourceReminders.normalize(reminderMinutes);
    final now = nowUtc();
    return _db.transaction(() async {
      final row = await _db
          .into(_events)
          .insertReturning(
            EventsCompanion.insert(
              title: checked.title,
              allDay: Value(allDay),
              startAt: checked.start,
              endAt: checked.end,
              timeZone: timeZone ?? TimeZones.localName,
              rrule: Value(rrule),
              color: Value(color),
              note: Value(note),
              searchText: Value(SearchText.of([title, note])),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      await _reminders.replace(row.id, minutes);
      return _toEvent(row, minutes);
    });
  }

  @override
  Future<void> updateEvent(Event event) {
    final checked = _validate(
      title: event.title,
      allDay: event.allDay,
      start: event.start,
      end: event.end,
      rrule: event.rrule,
    );
    final minutes = SourceReminders.normalize(event.reminderMinutes);
    return _db.transaction(() async {
      await (_db.update(_events)..where((e) => e.id.equals(event.id))).write(
        EventsCompanion(
          title: Value(checked.title),
          allDay: Value(event.allDay),
          startAt: Value(checked.start),
          endAt: Value(checked.end),
          timeZone: Value(event.timeZone),
          rrule: Value(event.rrule),
          exDates: Value(_encodeDates(event.exDates)),
          color: Value(event.color),
          note: Value(event.note),
          searchText: Value(SearchText.of([event.title, event.note])),
          updatedAt: Value(nowUtc()),
          isDirty: const Value(true),
        ),
      );
      await _reminders.replace(event.id, minutes);
    });
  }

  @override
  Future<void> excludeOccurrence(String eventId, DateTime occurrenceStart) =>
      _editExDates(eventId, (dates) => dates..add(occurrenceStart.toUtc()));

  @override
  Future<void> includeOccurrence(String eventId, DateTime occurrenceStart) =>
      _editExDates(eventId, (dates) => dates..remove(occurrenceStart.toUtc()));

  Future<void> _editExDates(
    String eventId,
    Set<DateTime> Function(Set<DateTime> dates) change,
  ) => _db.transaction(() async {
    final row = await _byId(eventId).getSingleOrNull();
    if (row == null) return;
    final dates = change(_decodeDates(row.exDates).toSet());
    await (_db.update(_events)..where((e) => e.id.equals(eventId))).write(
      EventsCompanion(
        exDates: Value(_encodeDates(dates)),
        updatedAt: Value(nowUtc()),
        isDirty: const Value(true),
      ),
    );
  });

  @override
  Future<void> deleteEvent(String id) => _setDeleted(id, nowUtc());

  @override
  Future<void> restoreEvent(String id) => _setDeleted(id, null);

  Future<void> _setDeleted(String id, DateTime? deletedAt) async {
    await (_db.update(_events)..where((e) => e.id.equals(id))).write(
      EventsCompanion(
        deletedAt: Value(deletedAt),
        updatedAt: Value(nowUtc()),
        isDirty: const Value(true),
      ),
    );
  }

  // ------------------------------------------------------------- mapping

  static ({String title, DateTime start, DateTime end}) _validate({
    required String title,
    required bool allDay,
    required DateTime start,
    required DateTime end,
    required String? rrule,
  }) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(title, 'title', 'blank');
    final s = start.toUtc();
    final e = end.toUtc();
    if (allDay &&
        (!EventTimes.isFloatingDate(start) ||
            !EventTimes.isFloatingDate(end))) {
      throw ArgumentError('All-day bounds must be floating dates');
    }
    if (e.isBefore(s)) throw ArgumentError('End before start');
    if (rrule != null && !EventRecurrence.isValid(rrule)) {
      throw ArgumentError.value(rrule, 'rrule', 'invalid');
    }
    return (title: trimmed, start: s, end: e);
  }

  Future<List<Event>> _toEvents(List<EventRow> rows) async {
    final minutes = await _reminders.minutesFor(rows.map((r) => r.id));
    return [for (final row in rows) _toEvent(row, minutes[row.id] ?? const [])];
  }

  static Event _toEvent(EventRow row, List<int> minutes) => Event(
    id: row.id,
    title: row.title,
    allDay: row.allDay,
    start: row.startAt.toUtc(),
    end: row.endAt.toUtc(),
    timeZone: row.timeZone,
    rrule: row.rrule,
    exDates: _decodeDates(row.exDates)..sort(),
    color: row.color,
    note: row.note,
    reminderMinutes: List.unmodifiable(minutes),
    createdAt: row.createdAt.toUtc(),
    updatedAt: row.updatedAt.toUtc(),
  );

  static String _encodeDates(Iterable<DateTime> dates) => jsonEncode([
    for (final d in dates.toList()..sort()) d.toUtc().toIso8601String(),
  ]);

  static List<DateTime> _decodeDates(String json) => [
    for (final s in (jsonDecode(json) as List<Object?>).cast<String>())
      DateTime.parse(s).toUtc(),
  ];
}
