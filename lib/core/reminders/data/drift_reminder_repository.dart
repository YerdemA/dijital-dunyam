import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder_repository.dart';
import 'package:drift/drift.dart';

class DriftReminderRepository implements ReminderRepository {
  new(this._db);

  final AppDatabase _db;

  $RemindersTable get _t => _db.reminders;

  SimpleSelectStatement<$RemindersTable, ReminderRow> _alive() =>
      _db.select(_t)..where((r) => r.deletedAt.isNull());

  @override
  Stream<List<Reminder>> watchAll() =>
      (_alive()..orderBy([(r) => OrderingTerm.asc(r.createdAt)])).watch().map(
        (rows) => rows.map(_toDomain).toList(),
      );

  @override
  Future<List<Reminder>> getAll() async =>
      (await _alive().get()).map(_toDomain).toList();

  @override
  Future<Reminder?> getById(String id) async {
    final row = await (_alive()..where((r) => r.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _toDomain(row);
  }

  @override
  Future<List<Reminder>> getStandaloneBetween(
    DateTime fromUtc,
    DateTime toUtc,
  ) async {
    final query = _alive()
      ..where(
        (r) =>
            r.sourceType.equalsValue(ReminderSourceType.standalone) &
            r.fireAt.isBetweenValues(fromUtc.toUtc(), toUtc.toUtc()),
      )
      ..orderBy([(r) => OrderingTerm.asc(r.fireAt)]);
    return (await query.get()).map(_toDomain).toList();
  }

  @override
  Future<Reminder> create({
    required ReminderSourceType sourceType,
    String? sourceId,
    int minutesBefore = 0,
    DateTime? fireAt,
    String? title,
    String? body,
  }) async {
    final now = nowUtc();
    final row = await _db
        .into(_t)
        .insertReturning(
          RemindersCompanion.insert(
            sourceType: sourceType,
            sourceId: Value(sourceId),
            minutesBefore: Value(minutesBefore),
            fireAt: Value(fireAt?.toUtc()),
            title: Value(title),
            body: Value(body),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    return _toDomain(row);
  }

  @override
  Future<void> update(Reminder reminder) async {
    await (_db.update(_t)..where((r) => r.id.equals(reminder.id))).write(
      RemindersCompanion(
        sourceType: Value(reminder.sourceType),
        sourceId: Value(reminder.sourceId),
        minutesBefore: Value(reminder.minutesBefore),
        fireAt: Value(reminder.fireAt?.toUtc()),
        title: Value(reminder.title),
        body: Value(reminder.body),
        updatedAt: Value(nowUtc()),
        isDirty: const Value(true),
      ),
    );
  }

  @override
  Future<void> delete(String id) => _setDeletedAt(id, nowUtc());

  @override
  Future<void> restore(String id) => _setDeletedAt(id, null);

  Future<void> _setDeletedAt(String id, DateTime? deletedAt) async {
    await (_db.update(_t)..where((r) => r.id.equals(id))).write(
      RemindersCompanion(
        deletedAt: Value(deletedAt),
        updatedAt: Value(nowUtc()),
        isDirty: const Value(true),
      ),
    );
  }

  static Reminder _toDomain(ReminderRow row) => Reminder(
    id: row.id,
    sourceType: row.sourceType,
    sourceId: row.sourceId,
    minutesBefore: row.minutesBefore,
    fireAt: row.fireAt?.toUtc(),
    title: row.title,
    body: row.body,
    createdAt: row.createdAt.toUtc(),
    updatedAt: row.updatedAt.toUtc(),
  );
}
