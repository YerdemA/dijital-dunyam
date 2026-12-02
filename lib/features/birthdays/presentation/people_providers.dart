import 'package:dijital_dunyam/features/birthdays/data/birthdays_providers.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'people_providers.g.dart';

/// Every person (alphabetical; the people page re-sorts by next birthday).
@riverpod
Stream<List<Person>> people(Ref ref) =>
    ref.watch(personRepositoryProvider).watchPeople();

/// A person with the next birthday as seen from a given day.
typedef UpcomingBirthday = ({Person person, DateTime date, int days});

/// Sorts [people] by their next birthday from [today] (a floating date),
/// then by name.
List<UpcomingBirthday> upcomingBirthdays(
  Iterable<Person> people,
  DateTime today,
) {
  final list = people.map((p) {
    final date = Birthdays.next(p, today);
    return (person: p, date: date, days: Birthdays.daysBetween(today, date));
  }).toList();
  return list..sort((a, b) {
    final byDays = a.days.compareTo(b.days);
    return byDays != 0
        ? byDays
        : a.person.name.toLowerCase().compareTo(b.person.name.toLowerCase());
  });
}
