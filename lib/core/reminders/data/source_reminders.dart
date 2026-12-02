import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder.dart';
import 'package:drift/drift.dart';

/// Reminder offsets attached to records of one [type] (events, birthdays),
/// kept in the shared `reminders` table.
///
/// Deleting the owner does not touch its reminder rows: sources skip
/// reminders of deleted owners, and a restore brings them back as they were.
class SourceReminders {
  const new(this._db, this.type);

  final AppDatabase _db;
  final ReminderSourceType type;

  /// Longest lead time a reminder may have (4 weeks). Reminder sources look
  /// this far past their window for occurrences.
  static const int maxMinutesBefore = 4 * 7 * 24 * 60;

  /// Normalizes user input: distinct, ascending; throws [ArgumentError] for
  /// values outside `0..maxMinutesBefore`.
  static List<int> normalize(Iterable<int> minutes) {
    for (final m in minutes) {
      if (m < 0 || m > maxMinutesBefore) {
        throw ArgumentError.value(m, 'reminderMinutes');
      }
    }
    return minutes.toSet().toList()..sort();
  }

  /// Live offsets per owner id (owners without reminders are absent).
  Future<Map<String, List<int>>> minutesFor(Iterable<String> ids) async {
    final idList = ids.toList();
    if (idList.isEmpty) return const {};
    final r = _db.reminders;
    final rows =
        await (_db.select(r)..where(
              (x) =>
                  x.sourceType.equalsValue(type) &
                  x.sourceId.isIn(idList) &
                  x.deletedAt.isNull(),
            ))
            .get();
    final result = <String, List<int>>{};
    for (final row in rows) {
      result.putIfAbsent(row.sourceId!, () => []).add(row.minutesBefore);
    }
    for (final list in result.values) {
      list.sort();
    }
    return result;
  }

  /// Makes the live offsets of [sourceId] equal to [minutes] (normalized):
  /// unchanged rows stay, removed ones are soft-deleted, new ones inserted.
  /// Call inside the owner's transaction.
  Future<void> replace(String sourceId, List<int> minutes) async {
    final r = _db.reminders;
    final now = nowUtc();
    final existing =
        await (_db.select(r)..where(
              (x) =>
                  x.sourceType.equalsValue(type) &
                  x.sourceId.equals(sourceId) &
                  x.deletedAt.isNull(),
            ))
            .get();
    final wanted = minutes.toSet();
    for (final row in existing) {
      if (!wanted.remove(row.minutesBefore)) {
        await (_db.update(r)..where((x) => x.id.equals(row.id))).write(
          RemindersCompanion(
            deletedAt: Value(now),
            updatedAt: Value(now),
            isDirty: const Value(true),
          ),
        );
      }
    }
    for (final m in wanted) {
      await _db
          .into(r)
          .insert(
            RemindersCompanion.insert(
              sourceType: type,
              sourceId: Value(sourceId),
              minutesBefore: Value(m),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
    }
  }
}
