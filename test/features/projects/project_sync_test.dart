import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder.dart';
import 'package:dijital_dunyam/features/lists/data/drift_collection_repository.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:dijital_dunyam/features/notes/data/drift_note_repository.dart';
import 'package:dijital_dunyam/features/projects/data/projects_repository.dart';
import 'package:dijital_dunyam/features/sync/data/sync_engine.dart';
import 'package:dijital_dunyam/features/sync/data/sync_state_store.dart';
import 'package:dijital_dunyam/features/tasks/data/drift_task_repository.dart';
import 'package:dijital_dunyam/features/tasks/data/task_reminder_source.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart' show Locale;
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../helpers/fakes.dart';

const _p = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';

class _Device {
  new(this.remote, this.user);

  final FakeSyncRemote remote;
  final String user;
  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  final covers = FakeCoverStore();
  late final notes = DriftNoteRepository(db);
  late final projects = ProjectsRepository(db, null);
  late final engine = SyncEngine(db, remote, covers, SyncStateStore(db));

  Future<void> open(String? id) => projects.setActiveProject(id);

  Future<void> sync({bool canEdit = true}) =>
      engine.syncProject(_p, user, canEdit: canEdit);

  Future<List<String>> titles() async => [
    for (final n in await notes.watchNotes().first) n.title,
  ];

  Future<void> rename(String title) async {
    final note = (await notes.watchNotes().first).single;
    await notes.updateNote(note.copyWith(title: title));
  }
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late FakeSyncRemote remote;
  late _Device a;
  late _Device b;

  setUp(() async {
    remote = FakeSyncRemote();
    a = _Device(remote, 'ua');
    b = _Device(remote, 'ub');
    await a.open(_p);
    await b.open(_p);
  });

  tearDown(() async {
    await a.db.close();
    await b.db.close();
  });

  group('scope', () {
    test('records made in a project show only there', () async {
      await a.notes.createNote(title: 'Proje');
      await a.open(null);
      await a.notes.createNote(title: 'Kişisel');
      expect(await a.titles(), ['Kişisel']);
      await a.open(_p);
      expect(await a.titles(), ['Proje']);
    });

    test('open screens follow a switch at once', () async {
      await a.notes.createNote(title: 'Proje');
      final seen = expectLater(
        a.notes.watchNotes().map((n) => n.length),
        emitsInOrder([1, 0]),
      );
      await pumpEventQueue();
      await a.open(null);
      await seen;
    });

    test('list items cannot be found from another space', () async {
      final lists = DriftCollectionRepository(a.db);
      final list = await lists.createCollection(
        name: 'Kitaplar',
        template: CollectionTemplate.values.first,
      );
      await lists.createItem(collectionId: list.id, title: 'Dune');
      expect(await lists.searchItems('dune').first, hasLength(1));
      await a.open(null);
      expect(await lists.searchItems('dune').first, isEmpty);
    });

    test('rows of a record follow it, not the open project', () async {
      final tasks = DriftTaskRepository(a.db, everyProject: true);
      await a.open(null);
      final task = await tasks.createTask(
        title: 'Fatura',
        dueDate: DateTime.utc(2026, 12, 24),
      );
      await a.open(_p);
      await tasks.updateTask(task.copyWith(reminderMinutes: [10]));
      final reminder = await a.db.select(a.db.reminders).getSingle();
      expect(reminder.sourceType, ReminderSourceType.task);
      expect(reminder.projectId, isNull);
    });

    test('personal reminders keep ringing while a project is open', () async {
      await a.open(null);
      await DriftTaskRepository(a.db).createTask(
        title: 'Fatura',
        dueDate: DateTime.utc(2026, 12, 24),
        reminderMinutes: [0],
      );
      await a.open(_p);
      final source = TaskReminderSource(
        DriftTaskRepository(a.db, everyProject: true),
        lookupAppLocalizations(const Locale('tr')),
        viewer: () => tz.UTC,
      );
      expect(
        await source.occurrencesBetween(
          DateTime.utc(2026, 12, 23),
          DateTime.utc(2026, 12, 25),
        ),
        hasLength(1),
      );
    });
  });

  group('sync', () {
    test('edits travel both ways and keep the author', () async {
      await a.notes.createNote(title: 'Plan');
      await a.sync();
      await b.sync();
      expect(await b.titles(), ['Plan']);

      await b.rename('Yeni plan');
      await b.sync();
      await a.sync();
      expect(await a.titles(), ['Yeni plan']);
      expect(remote.rows('notes').single['user_id'], 'ua');
      expect(await a.engine.hasDirtyProjectRows(_p), isFalse);
    });

    test(
      'personal rows pulled while a project is open stay personal',
      () async {
        await a.open(null);
        await a.notes.createNote(title: 'Günlük');
        await a.engine.run('ua');

        final second = _Device(remote, 'ua');
        addTearDown(second.db.close);
        await second.open(_p);
        await second.engine.run('ua');
        expect(await second.titles(), isEmpty);
        await second.open(null);
        expect(await second.titles(), ['Günlük']);
        final row = await second.db.select(second.db.notes).getSingle();
        expect(row.isDirty, isFalse);
      },
    );

    test('project sync leaves personal rows alone, and the reverse', () async {
      await a.notes.createNote(title: 'Proje');
      await a.open(null);
      await a.notes.createNote(title: 'Kişisel');
      await a.sync();
      expect(remote.rows('notes').single['title'], 'Proje');
      await a.engine.run('ua');
      expect(remote.rows('notes'), hasLength(2));
      expect(await a.titles(), ['Kişisel']);
    });

    test("a reader's edits are undone and never block updates", () async {
      await a.notes.createNote(title: 'Plan');
      await a.sync();
      await b.sync(canEdit: false);
      await b.rename('Okuyucu yazdı');
      await b.notes.createNote(title: 'Okuyucu notu');
      final uploads = remote.upsertCalls;

      await b.sync(canEdit: false);
      expect(remote.upsertCalls, uploads);
      expect(await b.titles(), ['Plan']);
      expect(await b.engine.hasDirtyProjectRows(_p), isFalse);

      await a.rename('Plan 2');
      await a.sync();
      await b.sync(canEdit: false);
      expect(await b.titles(), ['Plan 2']);
    });

    test('one row this device cannot store does not stop the rest', () async {
      await a.notes.createNote(title: 'Plan');
      await a.sync();
      remote.put('notes', {
        ...remote.rows('notes').single,
        'id': 'bbbbbbbb-bbbb-4bbb-8bbb-bbbbbbbbbbbb',
        'kind': 'from-a-newer-version',
      });
      await b.sync();
      expect(await b.titles(), ['Plan']);
    });

    test("a picture added to someone else's note reaches everyone", () async {
      remote.members[_p] = ['ua', 'ub'];
      await a.notes.createNote(title: 'Plan');
      await a.sync();
      await b.sync();
      await b.covers.write('pic.jpg', Uint8List.fromList([1, 2]));
      final note = (await b.notes.watchNotes().first).single;
      await b.notes.updateNote(note.copyWith(body: '![](image:pic.jpg)'));
      await b.sync();
      expect(remote.covers['ub'], contains('pic.jpg'));
      await a.sync();
      expect(await a.covers.read('pic.jpg'), [1, 2]);
    });
  });
}
