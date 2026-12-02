import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:drift/drift.dart';

/// See [Event] for the time representation of the columns.
@DataClassName('EventRow')
@TableIndex(name: 'events_start', columns: {#startAt})
class Events extends Table with SyncColumns {
  TextColumn get title => text()();
  TextColumn get note => text().nullable()();
  BoolColumn get allDay => boolean().withDefault(const Constant(false))();
  DateTimeColumn get startAt => dateTime()();
  DateTimeColumn get endAt => dateTime()();
  TextColumn get timeZone => text()();
  TextColumn get rrule => text().nullable()();

  /// JSON list of ISO-8601 occurrence starts removed from the series.
  TextColumn get exDates => text().withDefault(const Constant('[]'))();
  TextColumn get color => textEnum<EventColor>().nullable()();

  /// `SearchText.of(title, note)`; see core/utils (global search, Faz 5).
  TextColumn get searchText => text().withDefault(const Constant(''))();
}
