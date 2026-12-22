import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/row_identity.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:dijital_dunyam/features/sync/data/sync_engine.dart';
import 'package:dijital_dunyam/features/sync/data/sync_state_store.dart';
import 'package:dijital_dunyam/features/sync/domain/sync.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fakes.dart';

/// One device: its own database and cover folder.
class _Device {
  new(this.remote)
    : db = AppDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      ),
      covers = FakeCoverStore();

  final AppDatabase db;
  final FakeCoverStore covers;
  final FakeSyncRemote remote;

  late final SyncEngine engine = SyncEngine(
    db,
    remote,
    covers,
    SyncStateStore(db),
  );

  Future<SyncResult> sync([String user = 'u1']) => engine.run(user);

  Future<NoteRow?> note(String id) =>
      (db.select(db.notes)..where((n) => n.id.equals(id))).getSingleOrNull();

  Future<void> addNote(String id, String title, DateTime at) => db
      .into(db.notes)
      .insert(
        NotesCompanion.insert(
          id: Value(id),
          title: Value(title),
          createdAt: Value(at),
          updatedAt: Value(at),
        ),
      );

  /// An edit the way repositories do it: new content and `updated_at`.
  Future<void> editNote(String id, String title, DateTime at) =>
      (db.update(db.notes)..where((n) => n.id.equals(id))).write(
        NotesCompanion(title: Value(title), updatedAt: Value(at)),
      );
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  final t0 = DateTime.utc(2026, 12, 3, 9);
  DateTime t(int minutes) => t0.add(Duration(minutes: minutes));
  const n1 = '11111111-1111-4111-8111-111111111111';

  late FakeSyncRemote remote;
  late _Device a;
  late _Device b;

  setUp(() {
    remote = FakeSyncRemote();
    a = _Device(remote);
    b = _Device(remote);
  });

  tearDown(() async {
    await a.db.close();
    await b.db.close();
  });

  group('data moved from another account', () {
    /// A note with a tag and a reminder, synced to the old account and then
    /// moved to the new one on this device.
    Future<void> moved(_Device d) async {
      final db = d.db;
      await d.addNote(n1, 'Eski', t(0));
      await db
          .into(db.tags)
          .insert(
            TagsCompanion.insert(
              id: const Value('tag'),
              name: 'Ev',
              nameKey: 'ev',
              updatedAt: Value(t(0)),
            ),
          );
      await db
          .into(db.noteTags)
          .insert(
            NoteTagsCompanion.insert(
              id: const Value('note-tag'),
              noteId: n1,
              tagId: 'tag',
              updatedAt: Value(t(0)),
            ),
          );
      await db
          .into(db.reminders)
          .insert(
            RemindersCompanion.insert(
              id: const Value('reminder'),
              sourceType: ReminderSourceType.task,
              sourceId: const Value(n1),
              updatedAt: Value(t(0)),
            ),
          );
      await db.claimLocalData('old');
      await db.claimForeignData('new');
    }

    test('gets new ids, stays linked and syncs', () async {
      final old = _Device(remote);
      addTearDown(old.db.close);
      await moved(a);
      await old.addNote(n1, 'Eski', t(0));
      await old.sync('old');
      remote.visibleTo = 'new';

      await a.sync('new');

      final note = (await a.db.select(a.db.notes).get()).single;
      final link = (await a.db.select(a.db.noteTags).get()).single;
      final reminder = (await a.db.select(a.db.reminders).get()).single;
      expect(note.id, isNot(n1));
      expect(note.updatedAt, t(0));
      expect(link.noteId, note.id);
      expect(reminder.sourceId, note.id);
      expect(await a.engine.hasDirtyRows('new'), isFalse);
      // The old account keeps its copy.
      expect(remote.tables['notes']![n1]!['user_id'], 'old');
      expect(remote.tables['notes']![note.id]!['user_id'], 'new');
      expect(remote.rows('note_tags').single['note_id'], note.id);
      // Nothing moves again.
      expect((await a.sync('new')).pushed, 0);
    });

    test('two devices that moved it end up with one copy', () async {
      remote
        ..visibleTo = 'new'
        ..put('notes', {
          'id': n1,
          'user_id': 'old',
          'project_id': null,
          'updated_at': '2026-12-03T09:00:00+00:00',
        });
      await moved(a);
      await moved(b);
      await b.editNote(n1, 'Yeni', t(5));

      await a.sync('new');
      await b.sync('new');
      await a.sync('new');

      for (final d in [a, b]) {
        expect((await d.db.select(d.db.notes).get()).single.title, 'Yeni');
        expect(await d.db.select(d.db.noteTags).get(), hasLength(1));
        expect(await d.db.select(d.db.tags).get(), hasLength(1));
        expect(await d.db.select(d.db.reminders).get(), hasLength(1));
      }
      expect(remote.rows('notes'), hasLength(2));
    });

    test('a copy already here is merged, not duplicated', () async {
      await moved(a);
      await a.db.moveRowsToAccount('new', {
        'notes': {n1},
        'tags': {'tag'},
        'note_tags': {'note-tag'},
        'reminders': {'reminder'},
      });
      final copy = (await a.db.select(a.db.notes).get()).single.id;
      // The same data once more, e.g. from an old backup, newer here.
      await a.addNote(n1, 'Daha yeni', t(9));
      await a.db.moveRowsToAccount('new', {
        'notes': {n1},
      });
      final note = (await a.db.select(a.db.notes).get()).single;
      expect((note.id, note.title), (copy, 'Daha yeni'));
      expect(
        await a.db.customSelect('PRAGMA foreign_key_check').get(),
        isEmpty,
      );
    });

    test('an expired session changes no ids', () async {
      await a.addNote(n1, 'Not', t(0));
      await a.sync();
      await a.editNote(n1, 'Not 2', t(1));
      remote.failUpsert = SyncFailure.auth;
      await expectLater(a.sync(), throwsA(isA<SyncException>()));
      expect((await a.note(n1))!.title, 'Not 2');
    });
  });

  group('conversion', () {
    test('booleans and device-only columns', () {
      final row = SyncEngine.toRemote(_notes(a.db), {
        'id': n1,
        'is_pinned': 1,
        'is_dirty': 1,
        'updated_at': '2026-12-03T09:00:00.000Z',
      });
      expect(row['is_pinned'], isTrue);
      expect(row.containsKey('is_dirty'), isFalse);
    });

    test('cloud rows: booleans, Postgres timestamps, unknown columns', () {
      final row = SyncEngine.toLocal(_notes(a.db), {
        'id': n1,
        'is_pinned': false,
        'updated_at': '2026-12-03T12:00:00.123456+00:00',
        'deleted_at': null,
        'server_updated_at': '2026-12-03T12:00:01+00:00',
      });
      expect(row['is_pinned'], 0);
      expect(row['updated_at'], '2026-12-03T12:00:00.123456Z');
      expect(row['deleted_at'], isNull);
      expect(row['is_dirty'], 0);
      expect(row.containsKey('server_updated_at'), isFalse);
    });
  });

  group('two devices', () {
    test(
      'personal sync leaves project rows to the project sync path',
      () async {
        const projectId = 'aaaaaaaa-aaaa-4aaa-8aaa-aaaaaaaaaaaa';
        await a.db
            .into(a.db.appSettings)
            .insert(
              AppSettingsCompanion.insert(
                name: 'project.active',
                value: projectId,
              ),
            );
        await a.addNote(n1, 'Proje notu', t(0));

        expect((await a.note(n1))!.projectId, projectId);
        await a.sync();

        expect(remote.rows('notes'), isEmpty);
        expect((await a.note(n1))!.isDirty, isTrue);
      },
    );

    test('a new note reaches the other device, clean on both', () async {
      await a.addNote(n1, 'Market', t(0));

      final first = await a.sync();
      expect(first.pushed, 1);
      expect((await a.note(n1))!.isDirty, isFalse);
      expect((await a.note(n1))!.userId, 'u1');

      final second = await b.sync();
      expect(second.pulled, 1);
      final copy = (await b.note(n1))!;
      expect(copy.title, 'Market');
      expect(copy.isDirty, isFalse);
      expect(copy.updatedAt, t(0));

      // Nothing left to do on either side.
      expect((await a.sync()).pushed, 0);
      expect((await b.sync()).pushed, 0);
    });

    test(
      'an edit after the first sync is pushed (mark-dirty trigger)',
      () async {
        await a.addNote(n1, 'Market', t(0));
        await a.sync();
        await b.sync();

        await a.editNote(n1, 'Market + süt', t(5));
        expect((await a.note(n1))!.isDirty, isTrue);
        expect((await a.sync()).pushed, 1);
        await b.sync();

        expect((await b.note(n1))!.title, 'Market + süt');
      },
    );

    test(
      'concurrent edits: the later edit wins, whoever syncs first',
      () async {
        await a.addNote(n1, 'Market', t(0));
        await a.sync();
        await b.sync();

        await a.editNote(n1, 'A (eski)', t(1));
        await b.editNote(n1, 'B (yeni)', t(2));

        // The newer edit reaches the server first; the older push is refused.
        await b.sync();
        await a.sync();
        await b.sync();

        expect((await a.note(n1))!.title, 'B (yeni)');
        expect((await b.note(n1))!.title, 'B (yeni)');
        expect(remote.rows('notes').single['title'], 'B (yeni)');
        expect((await a.note(n1))!.isDirty, isFalse);
      },
    );

    test('concurrent edits the other way round', () async {
      await a.addNote(n1, 'Market', t(0));
      await a.sync();
      await b.sync();

      await a.editNote(n1, 'A (eski)', t(1));
      await b.editNote(n1, 'B (yeni)', t(2));

      await a.sync();
      await b.sync();
      await a.sync();

      expect((await a.note(n1))!.title, 'B (yeni)');
      expect((await b.note(n1))!.title, 'B (yeni)');
    });

    test('a delete travels as deleted_at', () async {
      await a.addNote(n1, 'Market', t(0));
      await a.sync();
      await b.sync();

      await (a.db.update(a.db.notes)..where((n) => n.id.equals(n1))).write(
        NotesCompanion(deletedAt: Value(t(3)), updatedAt: Value(t(3))),
      );
      await a.sync();
      await b.sync();

      expect((await b.note(n1))!.deletedAt, t(3));
    });

    test('guest data on both devices ends up as the union', () async {
      const n2 = '22222222-2222-4222-8222-222222222222';
      await a.addNote(n1, 'A notu', t(0));
      await b.addNote(n2, 'B notu', t(0));

      await a.sync();
      await b.sync();
      await a.sync();

      for (final d in [a, b]) {
        final titles = (await d.db.select(d.db.notes).get())
            .map((n) => n.title)
            .toSet();
        expect(titles, {'A notu', 'B notu'});
      }
    });

    test('children follow their parents (lists and items)', () async {
      const list = '33333333-3333-4333-8333-333333333333';
      await a.db
          .into(a.db.collections)
          .insert(
            CollectionsCompanion.insert(
              id: const Value(list),
              name: 'Kitaplar',
              template: CollectionTemplate.book,
            ),
          );
      await a.db
          .into(a.db.collectionItems)
          .insert(
            CollectionItemsCompanion.insert(
              collectionId: list,
              title: 'Dune',
              rating: const Value(5),
            ),
          );
      await a.sync();
      await b.sync();

      final item = await b.db.select(b.db.collectionItems).getSingle();
      expect(item.title, 'Dune');
      expect(item.rating, 5);
    });
  });

  group('pull', () {
    test(
      'pages through many changes, including rows with the same time',
      () async {
        // One upsert = one server time for all rows: ties broken by id.
        for (var i = 0; i < SyncEngine.pullPage + 30; i++) {
          await a.db
              .into(a.db.tags)
              .insert(TagsCompanion.insert(name: 'Etiket $i', nameKey: 'e$i'));
        }
        await a.sync();
        expect(remote.upsertCalls, greaterThan(1));

        final result = await b.sync();
        expect(result.pulled, SyncEngine.pullPage + 30);
        expect(await b.db.select(b.db.tags).get(), hasLength(530));
      },
    );

    test('a row committed late (older server time) is still pulled', () async {
      await a.addNote(n1, 'Market', t(0));
      await a.sync();
      await b.sync();

      // Another device's row whose server time is just before b's cursor.
      final late = remote.serverTime.subtract(const Duration(seconds: 30));
      remote.put('notes', {
        ...remote.rows('notes').single,
        'id': '44444444-4444-4444-8444-444444444444',
        'title': 'Geç gelen',
      }, at: late);

      await b.sync();
      final titles = (await b.db.select(b.db.notes).get()).map((n) => n.title);
      expect(titles, contains('Geç gelen'));
    });

    test(
      'a row this device cannot store is skipped, the rest arrive',
      () async {
        const list = '33333333-3333-4333-8333-333333333333';
        final base = {
          'collection_id': list,
          'status': 'planned',
          'search_text': '',
          'created_at': FakeSyncRemote.pgTime(t(0)),
          'updated_at': FakeSyncRemote.pgTime(t(0)),
          'user_id': 'u1',
        };
        remote
          ..put('collections', {
            'id': list,
            'name': 'Kitaplar',
            'template': 'book',
            'created_at': FakeSyncRemote.pgTime(t(0)),
            'updated_at': FakeSyncRemote.pgTime(t(0)),
            'user_id': 'u1',
          })
          ..put('collection_items', {
            ...base,
            'id': '55555555-5555-4555-8555-555555555555',
            'title': 'Bozuk',
            'rating': 99,
          })
          ..put('collection_items', {
            ...base,
            'id': '66666666-6666-4666-8666-666666666666',
            'title': 'Sağlam',
          });

        final result = await b.sync();

        expect(result.skipped, 1);
        final items = await b.db.select(b.db.collectionItems).get();
        expect(items.single.title, 'Sağlam');
      },
    );

    test(
      'a value from a newer app version is skipped; the table still reads',
      () async {
        const list = '33333333-3333-4333-8333-333333333333';
        remote
          ..put('collections', {
            'id': list,
            'name': 'Kitaplar',
            'template': 'book',
            'created_at': FakeSyncRemote.pgTime(t(0)),
            'updated_at': FakeSyncRemote.pgTime(t(0)),
            'user_id': 'u1',
          })
          ..put('collection_items', {
            'id': '77777777-7777-4777-8777-777777777777',
            'collection_id': list,
            'title': 'Yeni sürümden',
            'status': 'someday',
            'search_text': '',
            'created_at': FakeSyncRemote.pgTime(t(0)),
            'updated_at': FakeSyncRemote.pgTime(t(0)),
            'user_id': 'u1',
          });

        final result = await b.sync();

        expect(result.skipped, 1);
        expect(await b.db.select(b.db.collectionItems).get(), isEmpty);
        expect(await b.db.select(b.db.collections).get(), hasLength(1));
      },
    );

    test('after an app update everything is pulled once more', () async {
      await a.addNote(n1, 'Market', t(0));
      await a.sync();
      await b.sync();
      final store = SyncStateStore(b.db);
      expect(await store.cursor('notes'), isNotNull);

      // First version seen: the cursors stay.
      await store.repullAfterUpdate('0.2.0');
      expect(await store.cursor('notes'), isNotNull);
      await store.repullAfterUpdate('0.2.0');
      expect(await store.cursor('notes'), isNotNull);
      // A new version: start over (merging again changes nothing).
      await store.repullAfterUpdate('0.2.1');
      expect(await store.cursor('notes'), isNull);
      final engine = SyncEngine(
        b.db,
        remote,
        b.covers,
        store,
        appVersion: () async => '0.2.1',
      );
      final again = await engine.run('u1');
      expect(again.pulled, 0);
      expect((await b.note(n1))!.title, 'Market');
    });

    test('signing in with another account starts from scratch', () async {
      await a.addNote(n1, 'Market', t(0));
      await a.sync();
      await b.sync();
      final store = SyncStateStore(b.db);
      expect(await store.cursor('notes'), isNotNull);

      await store.useOwner('u2');
      expect(await store.cursor('notes'), isNull);
      expect(await store.lastSyncedAt(), isNull);
    });
  });

  test("another account's rows stay on the device, unsent", () async {
    await a.db
        .into(a.db.notes)
        .insert(
          NotesCompanion.insert(
            id: const Value(n1),
            title: const Value('Eski hesap'),
            userId: const Value('u2'),
            updatedAt: Value(t(0)),
          ),
        );

    expect((await a.sync()).pushed, 0);
    expect(remote.rows('notes'), isEmpty);
    expect((await a.note(n1))!.userId, 'u2');
  });

  group('failures', () {
    test('offline: rows stay dirty and the next run sends them', () async {
      await a.addNote(n1, 'Market', t(0));
      remote.failNext = SyncFailure.network;

      await expectLater(
        a.sync(),
        throwsA(
          isA<SyncException>().having(
            (e) => e.failure,
            'failure',
            SyncFailure.network,
          ),
        ),
      );
      expect((await a.note(n1))!.isDirty, isTrue);

      expect((await a.sync()).pushed, 1);
      expect((await a.note(n1))!.isDirty, isFalse);
    });

    test('an edit during a push keeps the row dirty', () async {
      await a.addNote(n1, 'Market', t(0));
      final slow = _EditDuringUpsert(
        remote,
        () => a.editNote(n1, 'Yeni', t(1)),
      );
      final engine = SyncEngine(a.db, slow, a.covers, SyncStateStore(a.db));

      await engine.run('u1');

      final row = (await a.note(n1))!;
      expect(row.title, 'Yeni');
      expect(row.isDirty, isTrue, reason: 'the edit was not sent yet');
    });
  });

  group('covers', () {
    const list = '33333333-3333-4333-8333-333333333333';
    final png = Uint8List.fromList([137, 80, 78, 71]);

    Future<void> item(_Device d, String cover) async {
      await d.db
          .into(d.db.collections)
          .insertOnConflictUpdate(
            CollectionsCompanion.insert(
              id: const Value(list),
              name: 'Kitaplar',
              template: CollectionTemplate.book,
            ),
          );
      await d.db
          .into(d.db.collectionItems)
          .insert(
            CollectionItemsCompanion.insert(
              collectionId: list,
              title: 'Dune',
              coverFile: Value(cover),
            ),
          );
    }

    test('used covers go up and come down on the other device', () async {
      await item(a, 'kapak.png');
      a.covers.files['kapak.png'] = png;

      final up = await a.sync();
      expect(up.coversUploaded, 1);
      expect(remote.covers['u1']!.keys, ['kapak.png']);

      final down = await b.sync();
      expect(down.coversDownloaded, 1);
      expect(b.covers.files['kapak.png'], png);
    });

    test('pictures in notes travel and are kept like covers', () async {
      await a.db
          .into(a.db.notes)
          .insert(
            NotesCompanion.insert(body: const Value('![](image:resim.png)')),
          );
      a.covers.files['resim.png'] = png;
      a.covers.modified['resim.png'] = DateTime.utc(2020);

      expect((await a.sync()).coversUploaded, 1);
      expect(a.covers.files.keys, ['resim.png']);
      expect((await b.sync()).coversDownloaded, 1);
      expect(b.covers.files['resim.png'], png);
    });

    test('unused covers older than a day are removed on both sides', () async {
      await item(a, 'kapak.png');
      a.covers.files
        ..['kapak.png'] = png
        ..['eski.png'] = png
        ..['yeni.png'] = png;
      final now = DateTime.utc(2026, 12, 10);
      a.covers.modified
        ..['kapak.png'] = now.subtract(const Duration(days: 30))
        ..['eski.png'] = now.subtract(const Duration(days: 2))
        ..['yeni.png'] = now.subtract(const Duration(hours: 1));
      remote.covers['u1'] = {
        'bulut-eski.png': (png, now.subtract(const Duration(days: 3))),
        'bulut-yeni.png': (png, now.subtract(const Duration(minutes: 5))),
      };

      await withClock(Clock.fixed(now), a.sync);

      expect(a.covers.files.keys, unorderedEquals(['kapak.png', 'yeni.png']));
      expect(
        remote.covers['u1']!.keys,
        unorderedEquals(['kapak.png', 'bulut-yeni.png']),
      );
    });
  });
}

TableInfo<Table, Object?> _notes(AppDatabase db) => db.notes;

/// Makes a local edit while the push is on its way.
class _EditDuringUpsert extends FakeSyncRemote {
  new(this._inner, this._edit);

  final FakeSyncRemote _inner;
  final Future<void> Function() _edit;
  bool _done = false;

  @override
  Future<void> upsert(String table, List<Map<String, Object?>> rows) async {
    if (!_done && table == 'notes') {
      _done = true;
      await _edit();
    }
    await _inner.upsert(table, rows);
  }
}
