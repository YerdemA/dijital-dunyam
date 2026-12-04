import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/features/tasks/domain/task.dart';
import 'package:drift/drift.dart';

/// See [Task] for the meaning of the columns.
@DataClassName('TaskRow')
@TableIndex(name: 'tasks_due', columns: {#dueDate})
class Tasks extends Table with SyncColumns {
  TextColumn get title => text()();
  TextColumn get note => text().nullable()();

  /// Floating date (UTC midnight).
  DateTimeColumn get dueDate => dateTime().nullable()();

  /// Wall-clock minute of [dueDate].
  IntColumn get dueMinute => integer().nullable()();
  TextColumn get priority =>
      textEnum<TaskPriority>().withDefault(const Constant('none'))();
  TextColumn get rrule => text().nullable()();
  DateTimeColumn get completedAt => dateTime().nullable()();

  /// `SearchText.of(title, note)`.
  TextColumn get searchText => text().withDefault(const Constant(''))();
}
