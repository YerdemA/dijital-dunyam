import 'package:dijital_dunyam/features/birthdays/domain/person.dart';

/// People with birthdays. Results are filtered `deletedAt IS NULL` and carry
/// their [Person.reminderMinutes] (stored in the shared reminders table).
abstract interface class PersonRepository {
  /// Alphabetical (Turkish-aware ordering is done in the UI).
  Stream<List<Person>> watchPeople();

  Future<List<Person>> getPeople();

  Stream<Person?> watchPerson(String id);

  Future<Person?> getPerson(String id);

  /// People whose name or note matches every term of [query] (alphabetical;
  /// empty for a blank query).
  Stream<List<Person>> searchPeople(String query);

  /// Throws [ArgumentError] for a blank name, an invalid date
  /// (see `Birthdays.isValid`) or a negative reminder.
  Future<Person> createPerson({
    required String name,
    required int month,
    required int day,
    int? year,
    String? note,
    List<int> reminderMinutes = const [Birthdays.onTheDay],
  });

  /// Writes every field and replaces the reminders (same validation).
  Future<void> updatePerson(Person person);

  Future<void> deletePerson(String id);

  Future<void> restorePerson(String id);
}
