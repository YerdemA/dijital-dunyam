@Tags(['e2e'])
library;

import 'dart:async';

import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/features/notes/data/drift_note_repository.dart';
import 'package:dijital_dunyam/features/projects/data/project_cloud_service.dart';
import 'package:dijital_dunyam/features/projects/data/projects_repository.dart';
import 'package:dijital_dunyam/features/projects/domain/project_cloud.dart';
import 'package:dijital_dunyam/features/sync/data/supabase_sync_remote.dart';
import 'package:dijital_dunyam/features/sync/data/sync_engine.dart';
import 'package:dijital_dunyam/features/sync/data/sync_state_store.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../helpers/fakes.dart';

/// Shared projects against a real (local!) Supabase; it creates users and
/// rows. See `supabase/README.md`. Skipped without the defines.
const _url = String.fromEnvironment('SUPABASE_URL');
const _key = String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY');

class _Device {
  final client = SupabaseClient(
    _url,
    _key,
    authOptions: const AuthClientOptions(
      authFlowType: AuthFlowType.implicit,
      autoRefreshToken: false,
    ),
  );
  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  final covers = FakeCoverStore();
  late final cloud = ProjectCloudService(client);
  late final projects = ProjectsRepository(db, cloud);
  late final notes = DriftNoteRepository(db);
  late final remote = SupabaseSyncRemote(client);
  late final engine = SyncEngine(db, remote, covers, SyncStateStore(db));

  String get user => client.auth.currentUser!.id;

  Future<void> sync(String project) async {
    final access = await projects.getProject(project);
    await engine.syncProject(project, user, canEdit: access!.role.canEdit);
  }

  Future<List<String>> titles() async => [
    for (final n in await notes.watchNotes().first) n.title,
  ];

  Future<void> rename(String title) async {
    final note = (await notes.watchNotes().first).single;
    await notes.updateNote(note.copyWith(title: title));
  }

  Future<void> close() async {
    await client.dispose();
    await db.close();
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test(
    'owner, editor and reader share a project',
    () async {
      final [owner, editor, reader] = [_Device(), _Device(), _Device()];
      for (final d in [owner, editor, reader]) {
        addTearDown(d.close);
      }

      final p = await owner.projects.create(name: 'Tatil', displayName: 'Ali');
      final codes = (await owner.projects.watchCodes(p.id).first)!;
      final asEditor = await editor.projects.join(
        code: ' ${codes.editor.toLowerCase()} ',
        displayName: 'Ece',
      );
      expect(asEditor, (id: p.id, name: 'Tatil', role: ProjectRole.editor));
      final asReader = await reader.projects.join(
        code: codes.reader,
        displayName: '',
      );
      expect(asReader.role, ProjectRole.reader);
      await expectLater(
        reader.projects.join(code: 'YOKBOYLEKOD', displayName: ''),
        throwsA(
          isA<ProjectException>().having(
            (e) => e.failure,
            'failure',
            ProjectFailure.invalidCode,
          ),
        ),
      );
      for (final d in [owner, editor, reader]) {
        await d.projects.setActiveProject(p.id);
      }

      // Live changes reach the others.
      final live = Completer<void>();
      final sub = editor.remote
          .remoteChanges(editor.user, ['notes'], projectId: p.id)
          .listen((_) => live.isCompleted ? null : live.complete());
      addTearDown(sub.cancel);
      await Future<void>.delayed(const Duration(seconds: 3));

      await owner.notes.createNote(title: 'Plan');
      await owner.sync(p.id);
      await live.future.timeout(const Duration(seconds: 15));

      await editor.sync(p.id);
      await reader.sync(p.id);
      expect(await editor.titles(), ['Plan']);
      expect(await reader.titles(), ['Plan']);

      // The editor changes the owner's record and adds a picture to it.
      await editor.covers.write('pic.jpg', Uint8List.fromList([1, 2, 3]));
      final note = (await editor.notes.watchNotes().first).single;
      await editor.notes.updateNote(
        note.copyWith(title: 'Plan 2', body: '![](image:pic.jpg)'),
      );
      await editor.sync(p.id);

      // The reader's own edit is dropped, the real one arrives.
      await reader.rename('Okuyucu');
      await reader.sync(p.id);
      await owner.sync(p.id);
      expect(await owner.titles(), ['Plan 2']);
      expect(await reader.titles(), ['Plan 2']);
      expect(await owner.covers.read('pic.jpg'), [1, 2, 3]);

      // Deleting reaches everyone.
      await editor.notes.deleteNote(note.id);
      await editor.sync(p.id);
      await owner.sync(p.id);
      expect(await owner.titles(), isEmpty);

      final log = await reader.projects.activity(p.id);
      expect(log.map((c) => c.action), [
        ProjectAction.deleted,
        ProjectAction.updated,
        ProjectAction.created,
      ]);
      expect(log.map((c) => c.actor), ['Ece', 'Ece', 'Ali']);

      // A renewed code replaces the old one; participants stay.
      await owner.projects.renewCode(p.id, ProjectRole.reader);
      await expectLater(
        editor.projects.join(code: codes.reader, displayName: ''),
        throwsA(isA<ProjectException>()),
      );
      await reader.projects.refresh();
      expect(await reader.projects.getProject(p.id), asReader);
    },
    skip: _url.isEmpty ? 'needs a local Supabase' : false,
    timeout: const Timeout(Duration(minutes: 2)),
  );
}
