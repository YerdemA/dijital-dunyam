import 'package:dijital_dunyam/core/database/app_database.steps.dart';
import 'package:dijital_dunyam/core/database/database_location.dart';
import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/reminders/data/reminders_table.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder.dart';
import 'package:dijital_dunyam/core/utils/image_refs.dart';
import 'package:dijital_dunyam/features/birthdays/data/people_table.dart';
import 'package:dijital_dunyam/features/calendar/data/events_table.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/diagrams/data/diagram_codec.dart';
import 'package:dijital_dunyam/features/diagrams/data/diagrams_table.dart';
import 'package:dijital_dunyam/features/lists/data/lists_tables.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:dijital_dunyam/features/notes/data/notes_tables.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/projects/data/projects_tables.dart';
import 'package:dijital_dunyam/features/routines/data/routines_tables.dart';
import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:dijital_dunyam/features/settings/data/app_settings_table.dart';
import 'package:dijital_dunyam/features/tables/data/grids_tables.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tasks/data/tasks_table.dart';
import 'package:dijital_dunyam/features/tasks/domain/task.dart';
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
    Tasks,
    Diagrams,
    Projects,
    ProjectSecrets,
  ],
  // `is_dirty` triggers for sync (schema v7).
  include: {'sync_triggers.drift'},
)
class AppDatabase extends _$AppDatabase {
  new([QueryExecutor? executor]) : super(executor ?? _open());

  static const String fileName = 'dijital_dunyam';

  /// `app_settings` name of the open project's id (missing = personal).
  /// `sync_triggers.drift` spells it out too.
  static const String activeProjectSetting = 'project.active';

  /// Keeps normal screens and project workspaces scoped to their selection.
  /// A missing `project.active` setting matches personal rows (`NULL`).
  Expression<bool> inActiveProject(Expression<String> projectId) =>
      projectId.isExp(
        subqueryExpression<String>(
          selectOnly(appSettings)
            ..addColumns([appSettings.value])
            ..where(appSettings.name.equals(activeProjectSetting)),
        ),
      );

  /// Whether the user already keeps anything here (a live note, list, event,
  /// person, routine, table or task). Used to skip the first-launch
  /// introduction on an existing install. Reminders do not count: theirs
  /// belong to those records, and standalone ones only come from the test
  /// notification.
  Future<bool> hasUserData() async {
    final tables = <TableInfo<Table, Object?>>[
      notes,
      collections,
      events,
      people,
      routines,
      grids,
      tasks,
      diagrams,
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

  /// Tables that leave the device (backups, cloud sync), parents before
  /// children (foreign-key order). Device settings (`app_settings`) stay.
  List<TableInfo<Table, Object?>> get syncedTables => [
    reminders,
    notes,
    tags,
    noteTags,
    collections,
    collectionItems,
    events,
    people,
    routines,
    routineLogs,
    grids,
    gridCells,
    tasks,
    diagrams,
  ];

  /// Gives rows without an owner to [userId] and marks them for upload:
  /// guest data joins the account at sign-in, and rows made while signed in
  /// (repositories leave `user_id` empty) get their owner here. Rows of
  /// another account are left alone (see [foreignRowCount]). Returns the
  /// number of rows changed.
  ///
  /// `updated_at` is kept: ownership is not an edit, so it must not win
  /// over a newer copy on another device.
  Future<int> claimLocalData(String userId) => transaction(() async {
    var changed = 0;
    for (final table in syncedTables) {
      changed += await customUpdate(
        'UPDATE "${table.actualTableName}" '
        'SET user_id = ?, is_dirty = 1 '
        'WHERE user_id IS NULL AND project_id IS NULL',
        variables: [Variable<String>(userId)],
        updates: {table},
      );
    }
    return changed;
  });

  /// Image files rows refer to: list covers, pictures in notes and in
  /// diagrams (deleted rows too, so undo brings them back). Sync and
  /// backups carry these.
  /// [includeDeleted] `false` leaves out deleted rows (backups).
  Future<Set<String>> usedImageFiles({bool includeDeleted = true}) async {
    final notDeleted = includeDeleted ? '' : ' AND deleted_at IS NULL';
    final covers = await customSelect(
      'SELECT DISTINCT cover_file FROM collection_items '
      'WHERE cover_file IS NOT NULL$notDeleted',
      readsFrom: {collectionItems},
    ).get();
    final notes = await customSelect(
      "SELECT body FROM notes WHERE body LIKE '%](image:%'$notDeleted",
      readsFrom: {this.notes},
    ).get();
    final pictures = await customSelect(
      'SELECT document FROM diagrams '
      "WHERE document LIKE '%\"img\":%'$notDeleted",
      readsFrom: {diagrams},
    ).get();
    return {
      for (final r in covers) r.read<String>('cover_file'),
      for (final r in notes) ...ImageRefs.inText(r.read<String>('body')),
      for (final r in pictures)
        ...DiagramCodec.imageFiles(r.read<String>('document')),
    };
  }

  /// Rows (not deleted) that belong to an account other than [userId]: left
  /// on this device by an earlier sign-in. They are not synced until the
  /// user moves ([claimForeignData]) or removes ([deleteForeignData]) them.
  Future<int> foreignRowCount(String userId) async {
    var count = 0;
    for (final table in syncedTables) {
      final row = await customSelect(
        'SELECT COUNT(*) AS c FROM "${table.actualTableName}" '
        'WHERE user_id IS NOT NULL AND user_id <> ? '
        'AND project_id IS NULL AND deleted_at IS NULL',
        variables: [Variable<String>(userId)],
        readsFrom: {table},
      ).getSingle();
      count += row.read<int>('c');
    }
    return count;
  }

  /// Moves another account's rows to [userId] (they are uploaded next sync).
  Future<int> claimForeignData(String userId) => transaction(() async {
    var changed = 0;
    for (final table in syncedTables) {
      changed += await customUpdate(
        'UPDATE "${table.actualTableName}" SET user_id = ?, is_dirty = 1 '
        'WHERE user_id IS NOT NULL AND user_id <> ? AND project_id IS NULL',
        variables: [Variable<String>(userId), Variable<String>(userId)],
        updates: {table},
      );
    }
    return changed;
  });

  /// Deletes another account's rows from this device for good (that
  /// account keeps what it synced). Children go first.
  Future<int> deleteForeignData(String userId) => transaction(() async {
    var deleted = 0;
    for (final table in syncedTables.reversed) {
      deleted += await customUpdate(
        'DELETE FROM "${table.actualTableName}" '
        'WHERE user_id IS NOT NULL AND user_id <> ? AND project_id IS NULL',
        variables: [Variable<String>(userId)],
        updates: {table},
        updateKind: UpdateKind.delete,
      );
    }
    return deleted;
  });

  /// After [userId]'s account is deleted, its rows on this device become
  /// guest data again (synced to the next account the user signs in with).
  Future<int> releaseAccountData(String userId) => transaction(() async {
    var changed = 0;
    for (final table in syncedTables) {
      changed += await customUpdate(
        'UPDATE "${table.actualTableName}" SET user_id = NULL, is_dirty = 1 '
        'WHERE user_id = ?',
        variables: [Variable<String>(userId)],
        updates: {table},
      );
    }
    return changed;
  });

  /// Deletes every synced row and the sync bookkeeping from this device
  /// (settings such as the theme stay). Children go first.
  Future<void> wipeUserData() => transaction(() async {
    for (final table in syncedTables.reversed) {
      await customUpdate(
        'DELETE FROM "${table.actualTableName}"',
        updates: {table},
        updateKind: UpdateKind.delete,
      );
    }
    await customUpdate(
      "DELETE FROM app_settings WHERE name LIKE 'sync.%'",
      updates: {appSettings},
      updateKind: UpdateKind.delete,
    );
  });

  @override
  int get schemaVersion => 14;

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
      // v7: sync — editing a row (new `updated_at`) marks it for upload.
      // Existing rows keep their flag (all still 1 unless synced).
      from6To7: (m, schema) async {
        for (final trigger in [
          schema.remindersMarkDirty,
          schema.notesMarkDirty,
          schema.tagsMarkDirty,
          schema.noteTagsMarkDirty,
          schema.collectionsMarkDirty,
          schema.collectionItemsMarkDirty,
          schema.eventsMarkDirty,
          schema.peopleMarkDirty,
          schema.routinesMarkDirty,
          schema.routineLogsMarkDirty,
          schema.gridsMarkDirty,
          schema.gridCellsMarkDirty,
        ]) {
          await m.createTrigger(trigger);
        }
      },
      // v8: to-do tasks (their reminders live in the reminders table).
      from7To8: (m, schema) async {
        await m.createTable(schema.tasks);
        await m.createIndex(schema.tasksDue);
        await m.createTrigger(schema.tasksMarkDirty);
      },
      // v9: richer table cells (tick box, tag, emoji, date, note) and the
      // tags of a table.
      from8To9: (m, schema) async {
        await m.addColumn(schema.grids, schema.grids.tags);
        await m.addColumn(schema.gridCells, schema.gridCells.checked);
        await m.addColumn(schema.gridCells, schema.gridCells.tagId);
        await m.addColumn(schema.gridCells, schema.gridCells.emoji);
        await m.addColumn(schema.gridCells, schema.gridCells.date);
        await m.addColumn(schema.gridCells, schema.gridCells.note);
      },
      // v10: a table's theme, header color and merged cells.
      from9To10: (m, schema) async {
        await m.addColumn(schema.grids, schema.grids.style);
      },
      from10To11: (m, schema) async {
        await m.addColumn(schema.grids, schema.grids.isTemplate);
      },
      // v12: diagrams (Faz 11).
      from11To12: (m, schema) async {
        await m.createTable(schema.diagrams);
        await m.createTrigger(schema.diagramsMarkDirty);
      },
      from12To13: (m, schema) async {
        for (final (table, column) in [
          (schema.reminders, schema.reminders.projectId),
          (schema.notes, schema.notes.projectId),
          (schema.tags, schema.tags.projectId),
          (schema.noteTags, schema.noteTags.projectId),
          (schema.collections, schema.collections.projectId),
          (schema.collectionItems, schema.collectionItems.projectId),
          (schema.events, schema.events.projectId),
          (schema.people, schema.people.projectId),
          (schema.routines, schema.routines.projectId),
          (schema.routineLogs, schema.routineLogs.projectId),
          (schema.grids, schema.grids.projectId),
          (schema.gridCells, schema.gridCells.projectId),
          (schema.tasks, schema.tasks.projectId),
          (schema.diagrams, schema.diagrams.projectId),
        ]) {
          await m.addColumn(table, column);
        }
        for (final trigger in [
          schema.remindersProjectScope,
          schema.notesProjectScope,
          schema.tagsProjectScope,
          schema.noteTagsProjectScope,
          schema.collectionsProjectScope,
          schema.collectionItemsProjectScope,
          schema.eventsProjectScope,
          schema.peopleProjectScope,
          schema.routinesProjectScope,
          schema.routineLogsProjectScope,
          schema.gridsProjectScope,
          schema.gridCellsProjectScope,
          schema.tasksProjectScope,
          schema.diagramsProjectScope,
        ]) {
          await m.createTrigger(trigger);
        }
        await m.createTable(schema.projects);
        await m.createTable(schema.projectSecrets);
      },
      from13To14: (m, schema) async {
        // Rows of a record now follow the record's project.
        for (final trigger in [
          schema.remindersProjectScope,
          schema.noteTagsProjectScope,
          schema.collectionItemsProjectScope,
          schema.routineLogsProjectScope,
          schema.gridCellsProjectScope,
        ]) {
          await m.drop(trigger);
          await m.createTrigger(trigger);
        }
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
