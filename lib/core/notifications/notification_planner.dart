import 'package:dijital_dunyam/core/notifications/reminder_occurrence.dart';

/// Pure sliding-window planning: which occurrences should be scheduled now.
class NotificationPlanner {
  const new({required this.window, required this.maxPending});

  final Duration window;
  final int maxPending;

  /// Returns the occurrences in `(now, now + window]`, earliest first,
  /// de-duplicated by notification id and capped at [maxPending].
  List<ReminderOccurrence> plan(
    Iterable<ReminderOccurrence> occurrences,
    DateTime now,
  ) {
    final nowUtc = now.toUtc();
    final end = nowUtc.add(window);
    final inWindow =
        occurrences
            .where(
              (o) => o.fireAtUtc.isAfter(nowUtc) && !o.fireAtUtc.isAfter(end),
            )
            .toList()
          ..sort((a, b) {
            final byTime = a.fireAtUtc.compareTo(b.fireAtUtc);
            return byTime != 0 ? byTime : a.sourceKey.compareTo(b.sourceKey);
          });

    final seen = <int>{};
    final result = <ReminderOccurrence>[];
    for (final o in inWindow) {
      if (result.length >= maxPending) break;
      if (seen.add(o.id)) result.add(o);
    }
    return result;
  }
}
