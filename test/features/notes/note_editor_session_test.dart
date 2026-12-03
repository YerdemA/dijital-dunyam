import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/features/notes/data/drift_note_repository.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/notes/presentation/note_editor_session.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

void main() {
  late AppDatabase db;
  late DriftNoteRepository repo;
  const debounce = Duration(milliseconds: 20);

  setUp(() {
    db = inMemoryDatabase();
    repo = DriftNoteRepository(db);
  });

  tearDown(() => db.close());

  Future<List<Note>> stored() => repo.watchNotes().first;

  Future<void> afterDebounce() => Future<void>.delayed(debounce * 3);

  group('new note', () {
    test('closing without content stores nothing', () async {
      final s = NoteEditorSession.create(repo, debounce: debounce)
        ..update((n) => n.copyWith(title: '   '));
      expect(await s.close(), isA<NoteDiscarded>());
      expect(await stored(), isEmpty);
    });

    test('is created once it has content, after the debounce', () async {
      final s = NoteEditorSession.create(repo, debounce: debounce)
        ..update((n) => n.copyWith(title: 'Al'));
      expect(await stored(), isEmpty, reason: 'not saved before debounce');
      await afterDebounce();
      final notes = await stored();
      expect(notes.single.title, 'Al');
      expect(s.isPersisted, isTrue);
      expect(s.note.id, notes.single.id);
    });

    test('quick edits create exactly one note', () async {
      final s = NoteEditorSession.create(repo, debounce: debounce)
        ..update((n) => n.copyWith(title: 'A'))
        ..update((n) => n.copyWith(title: 'Al'), immediate: true)
        ..update((n) => n.copyWith(title: 'Alı'), immediate: true)
        ..update((n) => n.copyWith(body: 'süt'));
      await s.close();
      final notes = await stored();
      expect(notes, hasLength(1));
      expect(notes.single.title, 'Alı');
      expect(notes.single.body, 'süt');
    });

    test('close saves pending text without waiting for the debounce', () async {
      final s = NoteEditorSession.create(
        repo,
        debounce: const Duration(hours: 1),
      )..update((n) => n.copyWith(body: 'not'));
      expect(await s.close(), isA<NoteKept>());
      expect((await stored()).single.body, 'not');
    });

    test('pin, color and tags are kept on creation', () async {
      final tag = await repo.createTag('Ev');
      final s = NoteEditorSession.create(repo, debounce: debounce)
        ..update((n) => n.copyWith(isPinned: true, color: NoteColor.blue))
        ..update((n) => n.copyWith(tagIds: {tag.id}))
        ..update((n) => n.copyWith(title: 'x'));
      await s.close();
      final note = (await stored()).single;
      expect(note.isPinned, isTrue);
      expect(note.color, NoteColor.blue);
      expect(note.tagIds, {tag.id});
    });
  });

  group('existing note', () {
    late Note note;
    setUp(() async => note = await repo.createNote(title: 'Eski'));

    test('changes are saved', () async {
      final s = NoteEditorSession.existing(repo, note, debounce: debounce)
        ..update((n) => n.copyWith(title: 'Yeni'));
      await afterDebounce();
      expect((await repo.getNote(note.id))!.title, 'Yeni');
      expect(await s.close(), isA<NoteKept>());
    });

    test('opening and closing without changes does not touch it', () async {
      final s = NoteEditorSession.existing(repo, note, debounce: debounce);
      await s.close();
      expect((await repo.getNote(note.id))!.updatedAt, note.updatedAt);
    });

    test('an emptied note is deleted on close (restorable)', () async {
      final s = NoteEditorSession.existing(repo, note, debounce: debounce)
        ..update((n) => n.copyWith(title: ''));
      final result = await s.close();
      expect(result, isA<NoteEmptiedAndDeleted>());
      expect(await stored(), isEmpty);

      await repo.restoreNote((result as NoteEmptiedAndDeleted).noteId);
      expect(await stored(), hasLength(1));
    });

    test('delete removes it; later updates are ignored', () async {
      final s = NoteEditorSession.existing(repo, note, debounce: debounce);
      expect(await s.delete(), note.id);
      s.update((n) => n.copyWith(title: 'geç'));
      await afterDebounce();
      expect(await stored(), isEmpty);
    });
  });

  test('delete of a never-stored note returns null', () async {
    final s = NoteEditorSession.create(repo, debounce: debounce);
    expect(await s.delete(), isNull);
  });

  group('kind conversion', () {
    final now = DateTime.utc(2026);
    var counter = 0;
    String id() => 'i${counter++}';

    test('text → checklist: one item per non-blank line', () {
      final note = Note(
        id: 'n',
        createdAt: now,
        updatedAt: now,
        body: 'süt\n\n  ekmek  \n',
      ).toChecklist(id);
      expect(note.kind, NoteKind.checklist);
      expect(note.body, '');
      expect(note.checklist.map((i) => i.text), ['süt', 'ekmek']);
      expect(note.checklist.every((i) => !i.done), isTrue);
    });

    test('text → checklist: list markers go, ticked boxes stay ticked', () {
      final note = Note(
        id: 'n',
        createdAt: now,
        updatedAt: now,
        body: '- [x] süt\n- [ ] ekmek\n* peynir\n2. yumurta\n**çay**',
      ).toChecklist(id);
      expect(note.checklist.map((i) => i.text), [
        'süt',
        'ekmek',
        'peynir',
        'yumurta',
        '**çay**',
      ]);
      expect(note.checklist.map((i) => i.done), [
        true,
        false,
        false,
        false,
        false,
      ]);
    });

    test('checklist → text: one to-do line per non-blank item', () {
      final note = Note(
        id: 'n',
        createdAt: now,
        updatedAt: now,
        kind: NoteKind.checklist,
        checklist: const [
          ChecklistItem(id: 'a', text: 'süt', done: true),
          ChecklistItem(id: 'b', text: ' '),
          ChecklistItem(id: 'c', text: 'ekmek'),
        ],
      ).toText();
      expect(note.kind, NoteKind.text);
      expect(note.checklist, isEmpty);
      expect(note.body, '- [x] süt\n- [ ] ekmek');
    });

    test('converting to the same kind is a no-op', () {
      final text = Note(id: 'n', createdAt: now, updatedAt: now, body: 'x');
      expect(text.toText(), same(text));
      final list = text.toChecklist(id);
      expect(list.toChecklist(id), same(list));
    });
  });
}
