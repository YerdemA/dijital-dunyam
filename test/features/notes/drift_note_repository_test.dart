import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/features/notes/data/drift_note_repository.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/notes/domain/note_repository.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late DriftNoteRepository repo;
  final t0 = DateTime.utc(2026, 12, 2, 9);

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    repo = DriftNoteRepository(db);
  });

  tearDown(() => db.close());

  /// Runs [body] with the clock fixed [minutes] after t0.
  Future<T> at<T>(int minutes, Future<T> Function() body) =>
      withClock(Clock.fixed(t0.add(Duration(minutes: minutes))), body);

  Future<List<String>> titles({String query = '', String? tagId}) async =>
      (await repo.watchNotes(query: query, tagId: tagId).first)
          .map((n) => n.title)
          .toList();

  group('notes', () {
    test(
      'create returns the stored note with defaults and UTC times',
      () async {
        final note = await at(0, () => repo.createNote(title: 'Alışveriş'));
        expect(note.title, 'Alışveriş');
        expect(note.body, '');
        expect(note.kind, NoteKind.text);
        expect(note.checklist, isEmpty);
        expect(note.color, isNull);
        expect(note.isPinned, isFalse);
        expect(note.tagIds, isEmpty);
        expect(note.createdAt, t0);
        expect(note.updatedAt.isUtc, isTrue);
        expect(await repo.getNote(note.id), note);
      },
    );

    test('checklist items round-trip through JSON', () async {
      const items = [
        ChecklistItem(id: 'a', text: 'Süt', done: true),
        ChecklistItem(id: 'b', text: 'Ekmek'),
      ];
      final note = await repo.createNote(
        kind: NoteKind.checklist,
        checklist: items,
        color: NoteColor.teal,
      );
      final stored = (await repo.getNote(note.id))!;
      expect(stored.checklist, items);
      expect(stored.kind, NoteKind.checklist);
      expect(stored.color, NoteColor.teal);
    });

    test('pinned first, then most recently updated', () async {
      await at(0, () => repo.createNote(title: 'eski'));
      await at(1, () => repo.createNote(title: 'sabit', isPinned: true));
      final yeni = await at(2, () => repo.createNote(title: 'yeni'));
      expect(await titles(), ['sabit', 'yeni', 'eski']);

      final eski = (await repo.watchNotes().first).last;
      await at(3, () => repo.updateNote(eski.copyWith(body: 'değişti')));
      expect(await titles(), ['sabit', 'eski', 'yeni']);
      expect(yeni.title, 'yeni');
    });

    test('update writes every field and bumps updatedAt', () async {
      final note = await at(0, () => repo.createNote(title: 'a'));
      await at(
        5,
        () => repo.updateNote(
          note.copyWith(
            title: 'b',
            body: 'gövde',
            isPinned: true,
            color: NoteColor.pink,
          ),
        ),
      );
      final stored = (await repo.getNote(note.id))!;
      expect(stored.title, 'b');
      expect(stored.body, 'gövde');
      expect(stored.isPinned, isTrue);
      expect(stored.color, NoteColor.pink);
      expect(stored.createdAt, t0);
      expect(stored.updatedAt, t0.add(const Duration(minutes: 5)));
    });

    test(
      'delete hides the note; restore brings it back with its tags',
      () async {
        final tag = await repo.createTag('Okul');
        final note = await repo.createNote(title: 'Ödev', tagIds: {tag.id});
        await repo.deleteNote(note.id);
        expect(await titles(), isEmpty);
        expect(await repo.getNote(note.id), isNull);

        await repo.restoreNote(note.id);
        expect((await repo.getNote(note.id))!.tagIds, {tag.id});
      },
    );

    test('rows are soft-deleted and marked dirty', () async {
      final note = await repo.createNote(title: 'x');
      await repo.deleteNote(note.id);
      final row = await (db.select(
        db.notes,
      )..where((n) => n.id.equals(note.id))).getSingle();
      expect(row.deletedAt, isNotNull);
      expect(row.isDirty, isTrue);
    });

    test('watchNote emits on change and null after delete', () async {
      final note = await repo.createNote(title: 'a');
      final stream = repo.watchNote(note.id);
      expect((await stream.first)!.title, 'a');
      await repo.updateNote(note.copyWith(title: 'b'));
      expect((await stream.first)!.title, 'b');
      await repo.deleteNote(note.id);
      expect(await stream.first, isNull);
    });

    test('isBlank ignores whitespace and empty checklist lines', () {
      final now = DateTime.utc(2026);
      Note n({String title = '', String body = '', List<ChecklistItem>? c}) =>
          Note(
            id: 'x',
            createdAt: now,
            updatedAt: now,
            title: title,
            body: body,
            checklist: c ?? const [],
          );
      expect(n(title: '  ', body: '\n').isBlank, isTrue);
      expect(
        n(
          c: const [ChecklistItem(id: 'a', text: ' ')],
        ).isBlank,
        isTrue,
      );
      expect(
        n(
          c: const [ChecklistItem(id: 'a', text: 'x')],
        ).isBlank,
        isFalse,
      );
      expect(n(body: 'x').isBlank, isFalse);
    });
  });

  group('search', () {
    setUp(() async {
      await at(
        0,
        () => repo.createNote(title: 'İstanbul gezisi', body: 'Ayasofya'),
      );
      await at(1, () => repo.createNote(title: 'Market', body: 'süt, ekmek'));
      await at(
        2,
        () => repo.createNote(
          title: 'Liste',
          kind: NoteKind.checklist,
          checklist: const [ChecklistItem(id: 'a', text: 'Çiçek sula')],
        ),
      );
      await at(3, () => repo.createNote(title: 'İndirim %50'));
    });

    test('is Turkish- and accent-insensitive', () async {
      expect(await titles(query: 'istanbul'), ['İstanbul gezisi']);
      expect(await titles(query: 'ISTANBUL'), ['İstanbul gezisi']);
      expect(await titles(query: 'SUT'), ['Market']);
      expect(await titles(query: 'cicek'), ['Liste']);
    });

    test('all terms must match, in any order', () async {
      expect(await titles(query: 'ekmek süt'), ['Market']);
      expect(await titles(query: 'ekmek istanbul'), isEmpty);
    });

    test('LIKE wildcards in the query are literal', () async {
      expect(await titles(query: '%'), ['İndirim %50']);
      expect(await titles(query: '_'), isEmpty);
    });

    test('blank query returns everything', () async {
      expect(await titles(query: '   '), hasLength(4));
    });

    test('search text follows edits', () async {
      final market = (await repo.watchNotes(query: 'market').first).single;
      await repo.updateNote(market.copyWith(title: 'Manav'));
      expect(await titles(query: 'market'), isEmpty);
      expect(await titles(query: 'manav'), ['Manav']);
    });
  });

  group('tags', () {
    test('createTag dedupes by normalized name', () async {
      final a = await repo.createTag(' Okul ');
      final b = await repo.createTag('OKUL');
      expect(b.id, a.id);
      expect(a.name, 'Okul');
      expect(await repo.watchTags().first, hasLength(1));
    });

    test('blank names are rejected', () {
      expect(() => repo.createTag('  '), throwsArgumentError);
    });

    test('tags are sorted by normalized name', () async {
      await repo.createTag('Şiir');
      await repo.createTag('ev');
      await repo.createTag('İş');
      expect((await repo.watchTags().first).map((t) => t.name), [
        'ev',
        'İş',
        'Şiir',
      ]);
    });

    test('rename clashes with another live tag are rejected', () async {
      final ev = await repo.createTag('Ev');
      await repo.createTag('İş');
      expect(
        () => repo.renameTag(ev.id, 'iş'),
        throwsA(isA<TagNameTakenException>()),
      );
      await repo.renameTag(ev.id, 'Yuva');
      expect((await repo.watchTags().first).map((t) => t.name), ['İş', 'Yuva']);
    });

    test(
      'add, remove and re-add a tag on a note (unique link revived)',
      () async {
        final tag = await repo.createTag('Okul');
        final note = await repo.createNote(title: 'Ödev');

        await repo.updateNote(note.copyWith(tagIds: {tag.id}));
        expect((await repo.getNote(note.id))!.tagIds, {tag.id});

        await repo.updateNote(note.copyWith(tagIds: {}));
        expect((await repo.getNote(note.id))!.tagIds, isEmpty);

        await repo.updateNote(note.copyWith(tagIds: {tag.id}));
        expect((await repo.getNote(note.id))!.tagIds, {tag.id});
        expect(await db.select(db.noteTags).get(), hasLength(1));
      },
    );

    test('tag filter returns only tagged notes', () async {
      final okul = await repo.createTag('Okul');
      await repo.createNote(title: 'Ödev', tagIds: {okul.id});
      await repo.createNote(title: 'Market');
      expect(await titles(tagId: okul.id), ['Ödev']);
    });

    test(
      'deleting a tag removes it from notes and the stream re-emits',
      () async {
        final okul = await repo.createTag('Okul');
        final note = await repo.createNote(title: 'Ödev', tagIds: {okul.id});
        final stream = repo.watchNote(note.id);
        expect((await stream.first)!.tagIds, {okul.id});

        await repo.deleteTag(okul.id);
        expect((await stream.first)!.tagIds, isEmpty);
        expect(await repo.watchTags().first, isEmpty);

        await repo.restoreTag(okul.id);
        expect((await stream.first)!.tagIds, {okul.id});
      },
    );

    test('re-creating a deleted tag revives it with its links', () async {
      final okul = await repo.createTag('Okul');
      final note = await repo.createNote(title: 'Ödev', tagIds: {okul.id});
      await repo.deleteTag(okul.id);

      final again = await repo.createTag('okul');
      expect(again.id, okul.id);
      expect(again.name, 'okul');
      expect((await repo.getNote(note.id))!.tagIds, {okul.id});
    });

    test('a note with several tags appears once', () async {
      final a = await repo.createTag('A');
      final b = await repo.createTag('B');
      await repo.createNote(title: 'çok', tagIds: {a.id, b.id});
      final notes = await repo.watchNotes().first;
      expect(notes, hasLength(1));
      expect(notes.single.tagIds, {a.id, b.id});
    });
  });
}
