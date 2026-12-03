import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/notes/presentation/note_preview.dart';
import 'package:dijital_dunyam/features/today/presentation/today_providers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final stamp = DateTime.utc(2026);

  group('birthdaysAhead', () {
    Person person(String name, int month, int day) => Person(
      id: name,
      name: name,
      month: month,
      day: day,
      createdAt: stamp,
      updatedAt: stamp,
    );

    test('keeps today up to 7 days later, soonest first', () {
      final today = DateTime.utc(2026, 12, 28);
      final result = birthdaysAhead([
        person('Yedi', 1, 4), // 7 days, across the year end
        person('Sekiz', 1, 5), // 8 days
        person('Bugün', 12, 28),
        person('Dün', 12, 27), // next year
        person('Yarın', 12, 29),
      ], today);
      expect(
        [for (final b in result) (b.person.name, b.days)],
        [('Bugün', 0), ('Yarın', 1), ('Yedi', 7)],
      );
    });

    test('29 February shows on 28 February in common years', () {
      final result = birthdaysAhead([
        person('Artık', 2, 29),
      ], DateTime.utc(2027, 2, 25));
      expect(result.single.date, DateTime.utc(2027, 2, 28));
    });
  });

  group('notePreview', () {
    Note note({
      String title = '',
      String body = '',
      List<String> items = const [],
    }) => Note(
      id: 'n',
      createdAt: stamp,
      updatedAt: stamp,
      title: title,
      body: body,
      kind: items.isEmpty ? NoteKind.text : NoteKind.checklist,
      checklist: [
        for (final (i, t) in items.indexed) ChecklistItem(id: '$i', text: t),
      ],
    );

    test('title with the first non-blank line', () {
      expect(notePreview(note(title: ' Alışveriş ', body: '\n  Süt\nEkmek')), (
        heading: 'Alışveriş',
        detail: 'Süt',
      ));
    });

    test('untitled: first line is the heading', () {
      expect(notePreview(note(body: 'Süt\nEkmek')), (
        heading: 'Süt',
        detail: 'Ekmek',
      ));
      expect(notePreview(note(body: 'Süt')), (heading: 'Süt', detail: null));
      expect(notePreview(note(items: ['', 'Yumurta', 'Un'])), (
        heading: 'Yumurta',
        detail: 'Un',
      ));
    });

    test('blank note has neither', () {
      expect(notePreview(note(body: ' \n ')), (heading: null, detail: null));
    });
  });
}
