import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:dijital_dunyam/features/birthdays/presentation/people_providers.dart';
import 'package:dijital_dunyam/features/notes/data/notes_providers.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'today_providers.g.dart';

/// What the Today tab shows beyond today itself.
abstract final class TodayPanel {
  /// Birthdays up to this many days ahead are listed (today included).
  static const int birthdayWindowDays = 7;
}

/// Pinned notes, most recently changed first.
@riverpod
Stream<List<Note>> pinnedNotes(Ref ref) => ref
    .watch(noteRepositoryProvider)
    .watchNotes()
    .map(
      (notes) => [
        for (final n in notes)
          if (n.isPinned) n,
      ],
    );

/// Birthdays from [today] (a floating date) to [TodayPanel.birthdayWindowDays]
/// days later, soonest first.
List<UpcomingBirthday> birthdaysAhead(
  Iterable<Person> people,
  DateTime today,
) => [
  for (final b in upcomingBirthdays(people, today))
    if (b.days <= TodayPanel.birthdayWindowDays) b,
];

/// Heading and one-line preview of a note in a list ([Note.title], else its
/// first line; `null` heading = untitled).
({String? heading, String? detail}) notePreview(Note note) {
  final lines = [
    ...note.body.split('\n'),
    for (final item in note.checklist) item.text,
  ].map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  final title = note.title.trim();
  if (title.isNotEmpty) {
    return (heading: title, detail: lines.isEmpty ? null : lines.first);
  }
  return switch (lines) {
    [] => (heading: null, detail: null),
    [final first] => (heading: first, detail: null),
    [final first, final second, ...] => (heading: first, detail: second),
  };
}
