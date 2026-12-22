import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/search_filter.dart';
import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/reminders/data/source_reminders.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder.dart';
import 'package:dijital_dunyam/core/utils/search_text.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person_repository.dart';
import 'package:drift/drift.dart';

/// [PersonRepository] on Drift.
class DriftPersonRepository implements PersonRepository {
  new(this._db, {this.everyProject = false})
    : _reminders = SourceReminders(_db, ReminderSourceType.birthday);

  final AppDatabase _db;

  /// Notifications work on everything the device holds, whichever project
  /// (or the personal space) is open.
  final bool everyProject;

  Expression<bool> _inScope(Expression<String> projectId) =>
      everyProject ? const Constant(true) : _db.inActiveProject(projectId);
  final SourceReminders _reminders;

  $PeopleTable get _people => _db.people;

  SimpleSelectStatement<$PeopleTable, PersonRow> _alive() => _db.select(_people)
    ..where((p) => p.deletedAt.isNull() & _inScope(p.projectId))
    ..orderBy([(p) => OrderingTerm.asc(p.name), (p) => OrderingTerm.asc(p.id)]);

  SimpleSelectStatement<$PeopleTable, PersonRow> _byId(String id) =>
      _db.select(_people)..where(
        (p) => p.id.equals(id) & p.deletedAt.isNull() & _inScope(p.projectId),
      );

  @override
  Stream<List<Person>> watchPeople() => _alive().watch().asyncMap(_toPeople);

  @override
  Stream<List<Person>> searchPeople(String query) {
    final where = searchFilter(_people.searchText, query);
    if (where == null) return Stream.value(const []);
    return (_alive()..where((_) => where)).watch().asyncMap(_toPeople);
  }

  @override
  Future<List<Person>> getPeople() async =>
      await _toPeople(await _alive().get());

  @override
  Stream<Person?> watchPerson(String id) => _byId(id)
      .watchSingleOrNull()
      .asyncMap(
        (row) async => row == null ? null : (await _toPeople([row])).single,
      );

  @override
  Future<Person?> getPerson(String id) async {
    final row = await _byId(id).getSingleOrNull();
    return row == null ? null : (await _toPeople([row])).single;
  }

  @override
  Future<Person> createPerson({
    required String name,
    required int month,
    required int day,
    int? year,
    String? note,
    List<int> reminderMinutes = const [Birthdays.onTheDay],
  }) {
    final checkedName = _validate(name, month: month, day: day, year: year);
    final minutes = SourceReminders.normalize(reminderMinutes);
    final now = nowUtc();
    return _db.transaction(() async {
      final row = await _db
          .into(_people)
          .insertReturning(
            PeopleCompanion.insert(
              name: checkedName,
              month: month,
              day: day,
              year: Value(year),
              note: Value(note),
              searchText: Value(SearchText.of([name, note])),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      await _reminders.replace(row.id, minutes);
      return _toPerson(row, minutes);
    });
  }

  @override
  Future<void> updatePerson(Person person) {
    final checkedName = _validate(
      person.name,
      month: person.month,
      day: person.day,
      year: person.year,
    );
    final minutes = SourceReminders.normalize(person.reminderMinutes);
    return _db.transaction(() async {
      await (_db.update(_people)..where((p) => p.id.equals(person.id))).write(
        PeopleCompanion(
          name: Value(checkedName),
          month: Value(person.month),
          day: Value(person.day),
          year: Value(person.year),
          note: Value(person.note),
          searchText: Value(SearchText.of([person.name, person.note])),
          updatedAt: Value(nowUtc()),
          isDirty: const Value(true),
        ),
      );
      await _reminders.replace(person.id, minutes);
    });
  }

  @override
  Future<void> deletePerson(String id) => _setDeleted(id, nowUtc());

  @override
  Future<void> restorePerson(String id) => _setDeleted(id, null);

  Future<void> _setDeleted(String id, DateTime? deletedAt) async {
    await (_db.update(_people)..where((p) => p.id.equals(id))).write(
      PeopleCompanion(
        deletedAt: Value(deletedAt),
        updatedAt: Value(nowUtc()),
        isDirty: const Value(true),
      ),
    );
  }

  static String _validate(
    String name, {
    required int month,
    required int day,
    required int? year,
  }) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(name, 'name', 'blank');
    final valid = Birthdays.isValid(
      month: month,
      day: day,
      year: year,
      currentYear: nowUtc().year,
    );
    if (!valid) throw ArgumentError('Invalid birthday $day.$month.$year');
    return trimmed;
  }

  Future<List<Person>> _toPeople(List<PersonRow> rows) async {
    final minutes = await _reminders.minutesFor(rows.map((r) => r.id));
    return [
      for (final row in rows) _toPerson(row, minutes[row.id] ?? const []),
    ];
  }

  static Person _toPerson(PersonRow row, List<int> minutes) => Person(
    id: row.id,
    name: row.name,
    month: row.month,
    day: row.day,
    year: row.year,
    note: row.note,
    reminderMinutes: List.unmodifiable(minutes),
    createdAt: row.createdAt.toUtc(),
    updatedAt: row.updatedAt.toUtc(),
  );
}
