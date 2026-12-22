import 'dart:convert';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/features/backup/data/drift_backup_repository.dart';
import 'package:dijital_dunyam/features/backup/domain/backup.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fakes.dart';

AppDatabase _memoryDb() => AppDatabase(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final t0 = DateTime.utc(2026, 12, 3, 9);
  final cover = Uint8List.fromList([1, 2, 3, 4]);

  late AppDatabase source;
  late FakeCoverStore sourceCovers;
  late DriftBackupRepository sourceRepo;
  late AppDatabase target;
  late FakeCoverStore targetCovers;
  late DriftBackupRepository targetRepo;

  setUp(() {
    source = _memoryDb();
    sourceCovers = FakeCoverStore();
    sourceRepo = DriftBackupRepository(source, sourceCovers);
    target = _memoryDb();
    targetCovers = FakeCoverStore();
    targetRepo = DriftBackupRepository(target, targetCovers);
  });

  tearDown(() async {
    await source.close();
    await target.close();
  });

  Future<T> at<T>(int minutes, Future<T> Function() body) =>
      withClock(Clock.fixed(t0.add(Duration(minutes: minutes))), body);

  /// A note with a tag, a list with a covered item (and a deleted one), and
  /// a routine with one check.
  Future<void> seed(AppDatabase db) => at(0, () async {
    await db
        .into(db.notes)
        .insert(
          NotesCompanion.insert(
            id: const Value('note-1'),
            title: const Value('Alışveriş'),
            kind: const Value(NoteKind.checklist),
            checklist: const Value([ChecklistItem(id: 'c1', text: 'Süt')]),
          ),
        );
    await db
        .into(db.tags)
        .insert(
          TagsCompanion.insert(
            id: const Value('tag-1'),
            name: 'Ev',
            nameKey: 'ev',
          ),
        );
    await db
        .into(db.noteTags)
        .insert(NoteTagsCompanion.insert(noteId: 'note-1', tagId: 'tag-1'));
    await db
        .into(db.collections)
        .insert(
          CollectionsCompanion.insert(
            id: const Value('list-1'),
            name: 'Kitaplar',
            template: CollectionTemplate.book,
          ),
        );
    await db
        .into(db.collectionItems)
        .insert(
          CollectionItemsCompanion.insert(
            id: const Value('item-1'),
            collectionId: 'list-1',
            title: 'Dune',
            rating: const Value(5),
            coverFile: const Value('cover-1.jpg'),
          ),
        );
    await db
        .into(db.collectionItems)
        .insert(
          CollectionItemsCompanion.insert(
            id: const Value('item-2'),
            collectionId: 'list-1',
            title: 'Silinen',
            coverFile: const Value('cover-2.jpg'),
            deletedAt: Value(t0),
          ),
        );
    await db
        .into(db.routines)
        .insert(
          RoutinesCompanion.insert(
            id: const Value('routine-1'),
            name: 'Su iç',
            frequency: RoutineFrequency.daily,
            startDate: t0,
            icon: RoutineIcon.water,
          ),
        );
    await db
        .into(db.routineLogs)
        .insert(
          RoutineLogsCompanion.insert(
            routineId: 'routine-1',
            day: t0,
            slot: 480,
            completedAt: Value(t0),
          ),
        );
  });

  Map<String, Object?> decode(Uint8List bytes) =>
      jsonDecode(utf8.decode(bytes)) as Map<String, Object?>;

  Uint8List encode(Map<String, Object?> json) => utf8.encode(jsonEncode(json));

  test('covers every table except device settings', () {
    final names = sourceRepo.tables.map((t) => t.actualTableName).toSet();
    final all = source.allTables.map((t) => t.actualTableName).toSet();
    expect(all.difference(names), {
      'app_settings',
      'projects',
      'project_secrets',
    });
  });

  group('export', () {
    test('writes header, all rows (deleted too) and live covers', () async {
      await seed(source);
      sourceCovers.files
        ..['cover-1.jpg'] = cover
        ..['cover-2.jpg'] = cover;

      final json = decode(await at(5, sourceRepo.export));

      expect(json['format'], DriftBackupRepository.format);
      expect(json['version'], DriftBackupRepository.version);
      expect(json['schemaVersion'], source.schemaVersion);
      expect(
        json['exportedAt'],
        t0.add(const Duration(minutes: 5)).toIso8601String(),
      );
      final tables = json['tables']! as Map<String, Object?>;
      expect(tables['collection_items'], hasLength(2));
      expect(tables['note_tags'], hasLength(1));
      expect(tables.containsKey('app_settings'), isFalse);
      expect(json['covers'], {'cover-1.jpg': base64Encode(cover)});
    });

    test('carries pictures of live notes too', () async {
      await source
          .into(source.notes)
          .insert(
            NotesCompanion.insert(
              body: const Value('Önce\n![](image:resim.png)\nSonra'),
            ),
          );
      await source
          .into(source.notes)
          .insert(
            NotesCompanion.insert(
              body: const Value('![](image:silinmis.png)'),
              deletedAt: Value(t0),
            ),
          );
      sourceCovers.files
        ..['resim.png'] = cover
        ..['silinmis.png'] = cover;
      final json = decode(await sourceRepo.export());
      expect(json['covers'], {'resim.png': base64Encode(cover)});
    });

    test('a missing cover file is skipped', () async {
      await seed(source);
      final json = decode(await sourceRepo.export());
      expect(json['covers'], isEmpty);
    });
  });

  group('read', () {
    test('summarises live items and covers', () async {
      await seed(source);
      sourceCovers.files['cover-1.jpg'] = cover;
      final backup = targetRepo.read(await at(5, sourceRepo.export));

      expect(backup.exportedAt, t0.add(const Duration(minutes: 5)));
      // note-1, item-1, routine-1 (item-2 is deleted; tags, lists and
      // checks are not "items").
      expect(backup.itemCount, 3);
      expect(backup.coverCount, 1);
    });

    void expectError(Uint8List bytes, BackupError error) => expect(
      () => targetRepo.read(bytes),
      throwsA(
        isA<BackupFormatException>().having((e) => e.error, 'error', error),
      ),
    );

    test('rejects files that are not a backup', () {
      expectError(Uint8List.fromList([0xff, 0xfe, 0x00]), BackupError.invalid);
      expectError(encode({'hello': 'world'}), BackupError.invalid);
      expectError(utf8.encode('[1, 2]'), BackupError.invalid);
    });

    test('rejects damaged rows', () async {
      final json = decode(await sourceRepo.export());
      (json['tables']! as Map<String, Object?>)['notes'] = [
        {'title': 'id yok', 'updated_at': t0.toIso8601String()},
      ];
      expectError(encode(json), BackupError.invalid);

      (json['tables']! as Map<String, Object?>)['notes'] = [
        {
          'id': 'x',
          'updated_at': t0.toIso8601String(),
          'title': {'nested': true},
        },
      ];
      expectError(encode(json), BackupError.invalid);
    });

    test('rejects backups from a newer app', () async {
      final json = decode(await sourceRepo.export());
      expectError(
        encode({...json, 'schemaVersion': source.schemaVersion + 1}),
        BackupError.newerVersion,
      );
      expectError(
        encode({...json, 'version': DriftBackupRepository.version + 1}),
        BackupError.newerVersion,
      );
    });
  });

  group('restore', () {
    test('into an empty database copies everything as stored', () async {
      await seed(source);
      sourceCovers.files['cover-1.jpg'] = cover;
      final backup = targetRepo.read(await sourceRepo.export());

      final result = await targetRepo.restore(backup);

      // 1 note + 1 tag + 1 note tag + 1 list + 2 items + 1 routine + 1 check.
      expect(result.added, 8);
      expect(result.updated, 0);
      expect(result.covers, 1);
      expect(targetCovers.files['cover-1.jpg'], cover);

      final note = await (target.select(
        target.notes,
      )..where((n) => n.id.equals('note-1'))).getSingle();
      expect(note.title, 'Alışveriş');
      expect(note.kind, NoteKind.checklist);
      expect(note.checklist.single.text, 'Süt');
      expect(note.createdAt, t0);
      expect(note.isDirty, isTrue);
      expect(note.userId, isNull);

      final items = await target.select(target.collectionItems).get();
      final deleted = items.singleWhere((i) => i.id == 'item-2');
      expect(deleted.deletedAt, t0);
      expect(items.singleWhere((i) => i.id == 'item-1').rating, 5);
      expect(await target.select(target.routineLogs).get(), hasLength(1));
    });

    test('notifies listeners (screens, notification sync)', () async {
      await seed(source);
      final backup = targetRepo.read(await sourceRepo.export());
      final updates = target
          .tableUpdates(TableUpdateQuery.onAllTables([target.routines]))
          .first;

      await targetRepo.restore(backup);

      expect(await updates.timeout(const Duration(seconds: 1)), isNotEmpty);
    });

    test('restoring the same backup twice changes nothing', () async {
      await seed(source);
      final backup = targetRepo.read(await sourceRepo.export());
      await targetRepo.restore(backup);

      final again = await targetRepo.restore(backup);
      expect(again.changedNothing, isTrue);
    });

    test('the newer copy of a row wins', () async {
      await seed(source);
      await seed(target);
      // Source: note edited later; target: routine edited later.
      await at(10, () async {
        await (source.update(
          source.notes,
        )..where((n) => n.id.equals('note-1'))).write(
          NotesCompanion(
            title: const Value('Yeni'),
            updatedAt: Value(t0.add(const Duration(minutes: 10))),
          ),
        );
        await (target.update(
          target.routines,
        )..where((r) => r.id.equals('routine-1'))).write(
          RoutinesCompanion(
            name: const Value('Yerel'),
            updatedAt: Value(t0.add(const Duration(minutes: 10))),
          ),
        );
      });
      await (source.update(source.routines)
            ..where((r) => r.id.equals('routine-1')))
          .write(const RoutinesCompanion(name: Value('Eski')));

      final result = await targetRepo.restore(
        targetRepo.read(await sourceRepo.export()),
      );

      expect(result.added, 0);
      expect(result.updated, 1);
      final note = await (target.select(
        target.notes,
      )..where((n) => n.id.equals('note-1'))).getSingle();
      expect(note.title, 'Yeni');
      final routine = await target.select(target.routines).getSingle();
      expect(routine.name, 'Yerel');
    });

    test('a later delete in the backup removes the local row', () async {
      await seed(source);
      await seed(target);
      await (source.update(
        source.notes,
      )..where((n) => n.id.equals('note-1'))).write(
        NotesCompanion(
          deletedAt: Value(t0.add(const Duration(minutes: 1))),
          updatedAt: Value(t0.add(const Duration(minutes: 1))),
        ),
      );

      await targetRepo.restore(targetRepo.read(await sourceRepo.export()));

      final note = await target.select(target.notes).getSingle();
      expect(note.deletedAt, t0.add(const Duration(minutes: 1)));
    });

    test('a check with the same slot under another id is skipped', () async {
      await seed(source);
      await seed(target);
      // Same routine, day and slot, but a different log id (checked on
      // both devices).
      final logs = await target.select(target.routineLogs).get();
      expect(
        logs.single.id,
        isNot((await source.select(source.routineLogs).getSingle()).id),
      );

      final result = await targetRepo.restore(
        targetRepo.read(await sourceRepo.export()),
      );

      expect(result.added, 0);
      expect(await target.select(target.routineLogs).get(), hasLength(1));
    });

    test(
      'ignores unknown columns and keeps defaults for missing ones',
      () async {
        await seed(source);
        final json = decode(await sourceRepo.export());
        final notes =
            (json['tables']! as Map<String, Object?>)['notes']!
                as List<Object?>;
        final row = notes.single! as Map<String, Object?>
          ..['from_the_future'] = 'x'
          ..remove('is_pinned');

        await targetRepo.restore(targetRepo.read(encode(json)));

        expect(row.containsKey('is_pinned'), isFalse);
        final note = await target.select(target.notes).getSingle();
        expect(note.isPinned, isFalse);
      },
    );

    test('a failing row rolls the whole restore back', () async {
      await seed(source);
      final json = decode(await sourceRepo.export());
      final items =
          (json['tables']! as Map<String, Object?>)['collection_items']!
              as List<Object?>;
      // Breaks the rating CHECK constraint.
      (items.first! as Map<String, Object?>)['rating'] = 99;

      await expectLater(
        targetRepo.restore(targetRepo.read(encode(json))),
        throwsA(isA<Exception>()),
      );
      expect(await target.select(target.notes).get(), isEmpty);
      expect(targetCovers.files, isEmpty);
    });

    test('cover names that could leave the folder are ignored', () async {
      final json = decode(await sourceRepo.export());
      json['covers'] = {
        '../evil.jpg': base64Encode(cover),
        'ok.jpg': base64Encode(cover),
        'bad.jpg': 'not base64!',
      };

      final result = await targetRepo.restore(targetRepo.read(encode(json)));

      expect(result.covers, 1);
      expect(targetCovers.files.keys, ['ok.jpg']);
    });
  });
}
