import 'package:dijital_dunyam/core/database/app_database.steps.dart';
import 'package:dijital_dunyam/core/database/database_location.dart';
import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/reminders/data/reminders_table.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder.dart';
import 'package:dijital_dunyam/features/birthdays/data/people_table.dart';
import 'package:dijital_dunyam/features/calendar/data/events_table.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/lists/data/lists_tables.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:dijital_dunyam/features/notes/data/notes_tables.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/routines/data/routines_tables.dart';
import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:dijital_dunyam/features/settings/data/app_settings_table.dart';
import 'package:dijital_dunyam/features/tables/data/grids_tables.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

/// The app's local database (source of truth, offline-first).
///
/// Schema changes: bump [schemaVersion], run
/// `dart run drift_dev make-migrations`, add the step to [migration] and
/// commit the new file in `drift_schemas/`. Never skip a migration.
@DriftDatabase(
  tables: [
    Reminders,
    AppSettings,
    Notes,
    Tags,
    NoteTags,
    Collections,
    CollectionItems,
    Events,
    People,
    Routines,
    RoutineLogs,
    Grids,
    GridCells,
  ],
)
class AppDatabase extends _$AppDatabase {
  new([QueryExecutor? executor]) : super(executor ?? _open());

  static const String fileName = 'dijital_dunyam';

  /// Whether the user already keeps anything here (a live note, list, event,
  /// person, routine or table). Used to skip the first-launch introduction
  /// on an existing install. Reminders do not count: theirs belong to those
  /// records, and standalone ones only come from the test notification.
  Future<bool> hasUserData() async {
    final tables = <TableInfo<Table, Object?>>[
      notes,
      collections,
      events,
      people,
      routines,
      grids,
    ];
    final query = tables
        .map(
          (t) =>
              'SELECT 1 FROM "${t.actualTableName}" WHERE deleted_at IS NULL',
        )
        .join(' UNION ALL ');
    final rows = await customSelect(
      'SELECT EXISTS($query) AS found',
      readsFrom: tables.toSet(),
    ).getSingle();
    return rows.read<bool>('found');
  }

  @override
  int get schemaVersion => 6;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (m) => m.createAll(),
    onUpgrade: stepByStep(
      // v2: device-local key-value settings (theme style and mode).
      from1To2: (m, schema) async {
        await m.createTable(schema.appSettings);
      },
      // v3: notes (+ tags) and lists (collections + items).
      from2To3: (m, schema) async {
        await m.createTable(schema.notes);
        await m.createTable(schema.tags);
        await m.createTable(schema.noteTags);
        await m.createTable(schema.collections);
        await m.createTable(schema.collectionItems);
        await m.createIndex(schema.collectionItemsCollection);
      },
      // v4: calendar events and birthdays (people). Their reminders live in
      // the existing reminders table.
      from3To4: (m, schema) async {
        await m.createTable(schema.events);
        await m.createIndex(schema.eventsStart);
        await m.createTable(schema.people);
      },
      // v5: routines and their daily checks.
      from4To5: (m, schema) async {
        await m.createTable(schema.routines);
        await m.createTable(schema.routineLogs);
        await m.createIndex(schema.routineLogsSlot);
        await m.createIndex(schema.routineLogsDay);
      },
      // v6: user tables (timetables) and their cells.
      from5To6: (m, schema) async {
        await m.createTable(schema.grids);
        await m.createTable(schema.gridCells);
        await m.createIndex(schema.gridCellsPosition);
      },
    ),
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  static QueryExecutor _open() => driftDatabase(
    name: fileName,
    // The Android background refresh (workmanager) opens the same DB.
    native: DriftNativeOptions(
      shareAcrossIsolates: true,
      // App support directory, not the user's Documents folder.
      databasePath: () => resolveDatabasePath(fileName),
    ),
  );
}
