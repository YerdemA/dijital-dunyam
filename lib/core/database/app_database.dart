import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/reminders/data/reminders_table.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder.dart';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// The app's local database (source of truth, offline-first).
///
/// Schema changes: bump [schemaVersion], run
/// `dart run drift_dev make-migrations`, add the step to [migration] and
/// commit the new file in `drift_schemas/`. Never skip a migration.
@DriftDatabase(tables: [Reminders])
class AppDatabase extends _$AppDatabase {
  new([QueryExecutor? executor]) : super(executor ?? _open());

  static const String fileName = 'dijital_dunyam';

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  static QueryExecutor _open() => driftDatabase(
    name: fileName,
    // The Android background refresh (workmanager) opens the same DB.
    native: const DriftNativeOptions(shareAcrossIsolates: true),
  );
}
