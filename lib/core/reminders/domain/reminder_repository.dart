import 'package:dijital_dunyam/core/reminders/domain/reminder.dart';

abstract interface class ReminderRepository {
  /// All non-deleted reminders; emits on every change.
  Stream<List<Reminder>> watchAll();

  Future<List<Reminder>> getAll();

  Future<Reminder?> getById(String id);

  /// Standalone reminders whose [Reminder.fireAt] is in `[fromUtc, toUtc]`.
  Future<List<Reminder>> getStandaloneBetween(DateTime fromUtc, DateTime toUtc);

  Future<Reminder> create({
    required ReminderSourceType sourceType,
    String? sourceId,
    int minutesBefore = 0,
    DateTime? fireAt,
    String? title,
    String? body,
  });

  Future<void> update(Reminder reminder);

  /// Soft delete (sets `deletedAt`). Reversible with [restore] ("Geri al").
  Future<void> delete(String id);

  Future<void> restore(String id);
}
