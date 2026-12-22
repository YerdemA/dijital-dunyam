@Tags(['e2e'])
library;

import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/features/notes/data/drift_note_repository.dart';
import 'package:dijital_dunyam/features/sync/data/supabase_sync_remote.dart';
import 'package:dijital_dunyam/features/sync/data/sync_engine.dart';
import 'package:dijital_dunyam/features/sync/data/sync_state_store.dart';
import 'package:dijital_dunyam/features/tasks/data/drift_task_repository.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../helpers/fakes.dart';

/// Data moved to another account, against a real (local!) Supabase. See
/// `projects_cloud_test.dart`.
const _url = String.fromEnvironment('SUPABASE_URL');
const _key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test(
    "another account's data moves to the new account and syncs",
    () async {
      Future<SupabaseClient> account() async {
        final client = SupabaseClient(
          _url,
          _key,
          authOptions: const AuthClientOptions(
            authFlowType: AuthFlowType.implicit,
            autoRefreshToken: false,
          ),
        );
        addTearDown(client.dispose);
        await client.auth.signInAnonymously();
        return client;
      }

      AppDatabase device() {
        final db = AppDatabase(
          DatabaseConnection(
            NativeDatabase.memory(),
            closeStreamsSynchronously: true,
          ),
        );
        addTearDown(db.close);
        return db;
      }

      Future<void> sync(SupabaseClient client, AppDatabase db) => SyncEngine(
        db,
        SupabaseSyncRemote(client),
        FakeCoverStore(),
        SyncStateStore(db),
      ).run(client.auth.currentUser!.id);

      final before = await account();
      final after = await account();
      final db = device();
      final notes = DriftNoteRepository(db);
      final tag = await notes.createTag('Ev');
      await notes.createNote(title: 'Not', tagIds: {tag.id});
      await DriftTaskRepository(db).createTask(
        title: 'Fatura',
        dueDate: DateTime.utc(2026, 12, 24),
        reminderMinutes: [10],
      );
      await sync(before, db);

      await db.claimForeignData(after.auth.currentUser!.id);
      await sync(after, db);

      final fresh = device();
      await sync(after, fresh);
      final note = (await DriftNoteRepository(fresh).watchNotes().first).single;
      expect(note.title, 'Not');
      expect(note.tagIds, hasLength(1));
      final task = await fresh.select(fresh.tasks).getSingle();
      final reminder = await fresh.select(fresh.reminders).getSingle();
      expect(reminder.sourceId, task.id);

      // The old account still has its own copy.
      final old = device();
      await sync(before, old);
      final kept = (await DriftNoteRepository(old).watchNotes().first).single;
      expect(kept.title, 'Not');
      expect(kept.id, isNot(note.id));
    },
    skip: _url.isEmpty ? 'needs a local Supabase' : false,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
