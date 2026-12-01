import 'package:dijital_dunyam/core/notifications/notification_planner.dart';
import 'package:dijital_dunyam/core/notifications/reminder_occurrence.dart';
import 'package:flutter_test/flutter_test.dart';

ReminderOccurrence occ(String key, DateTime at) =>
    ReminderOccurrence(sourceKey: key, fireAtUtc: at, title: key);

void main() {
  final now = DateTime.utc(2026, 12, 1, 12);
  const planner = NotificationPlanner(
    window: Duration(days: 14),
    maxPending: 3,
  );

  test('keeps only occurrences in (now, now + window]', () {
    final result = planner.plan([
      occ('past', now.subtract(const Duration(minutes: 1))),
      occ('now', now),
      occ('soon', now.add(const Duration(minutes: 1))),
      occ('edge', now.add(const Duration(days: 14))),
      occ('late', now.add(const Duration(days: 14, minutes: 1))),
    ], now);
    expect(result.map((o) => o.sourceKey), ['soon', 'edge']);
  });

  test('sorts earliest first and caps at maxPending', () {
    final result = planner.plan([
      occ('d', now.add(const Duration(hours: 4))),
      occ('a', now.add(const Duration(hours: 1))),
      occ('c', now.add(const Duration(hours: 3))),
      occ('b', now.add(const Duration(hours: 2))),
    ], now);
    expect(result.map((o) => o.sourceKey), ['a', 'b', 'c']);
  });

  test('de-duplicates the same source at the same minute', () {
    final at = now.add(const Duration(hours: 1));
    final result = planner.plan([
      occ('a', at),
      occ('a', at.add(const Duration(seconds: 30))),
    ], now);
    expect(result, hasLength(1));
  });

  test('works with local DateTime input', () {
    final result = planner.plan([
      occ('a', now.add(const Duration(hours: 1))),
    ], now.toLocal());
    expect(result, hasLength(1));
  });
}
