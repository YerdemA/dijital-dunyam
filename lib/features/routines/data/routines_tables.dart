// Drift's CHECK idiom refers to the column getter inside its own definition.
// ignore_for_file: recursive_getters

import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:drift/drift.dart';

/// See [Routine] for the meaning of the columns.
@DataClassName('RoutineRow')
class Routines extends Table with SyncColumns {
  TextColumn get name => text()();
  TextColumn get frequency => textEnum<RoutineFrequency>()();

  /// Bit `1 << (weekday - 1)` per [DateTime.monday]..[DateTime.sunday].
  IntColumn get weekdays => integer().withDefault(const Constant(0))();
  IntColumn get intervalDays => integer()
      .check(intervalDays.isBetweenValues(1, RoutineSchedule.maxInterval))
      .withDefault(const Constant(1))();

  /// Floating date.
  DateTimeColumn get startDate => dateTime()();

  /// JSON list of minutes after midnight.
  TextColumn get times => text().withDefault(const Constant('[]'))();
  BoolColumn get remind => boolean().withDefault(const Constant(true))();
  TextColumn get icon => textEnum<RoutineIcon>()();
  TextColumn get color => textEnum<RoutineColor>().nullable()();

  /// `SearchText.of(name)`; see core/utils (global search, Faz 5).
  TextColumn get searchText => text().withDefault(const Constant(''))();
}

/// One row per (routine, day, slot) that was ever checked or snoozed.
@DataClassName('RoutineLogRow')
@TableIndex(
  name: 'routine_logs_slot',
  columns: {#routineId, #day, #slot},
  unique: true,
)
@TableIndex(name: 'routine_logs_day', columns: {#day})
class RoutineLogs extends Table with SyncColumns {
  TextColumn get routineId => text().references(Routines, #id)();

  /// Floating date.
  DateTimeColumn get day => dateTime()();

  /// Minute of day, or [RoutineSchedule.untimed].
  IntColumn get slot => integer()();
  DateTimeColumn get completedAt => dateTime().nullable()();
  DateTimeColumn get snoozedUntil => dateTime().nullable()();
}
