import 'package:dijital_dunyam/core/notifications/reminder_occurrence.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder_repository.dart';

/// Occurrences of standalone reminders (fixed `fireAt`).
class StandaloneReminderSource implements ReminderSource {
  new(this._repository, {required this.defaultTitle});

  final ReminderRepository _repository;

  /// Localized fallback title for reminders without one.
  final String defaultTitle;

  @override
  Future<List<ReminderOccurrence>> occurrencesBetween(
    DateTime fromUtc,
    DateTime toUtc,
  ) async {
    final reminders = await _repository.getStandaloneBetween(fromUtc, toUtc);
    return [
      for (final r in reminders)
        if (r.fireAt != null)
          ReminderOccurrence(
            sourceKey: 'reminder:${r.id}',
            fireAtUtc: r.fireAt!,
            title: r.title ?? defaultTitle,
            body: r.body,
          ),
    ];
  }
}
