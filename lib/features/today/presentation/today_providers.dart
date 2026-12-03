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
