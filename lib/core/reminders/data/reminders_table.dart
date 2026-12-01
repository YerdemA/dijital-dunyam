import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder.dart';
import 'package:drift/drift.dart';

@DataClassName('ReminderRow')
class Reminders extends Table with SyncColumns {
  TextColumn get sourceType => textEnum<ReminderSourceType>()();
  TextColumn get sourceId => text().nullable()();
  IntColumn get minutesBefore => integer().withDefault(const Constant(0))();
  DateTimeColumn get fireAt => dateTime().nullable()();
  TextColumn get title => text().nullable()();
  TextColumn get body => text().nullable()();
}
