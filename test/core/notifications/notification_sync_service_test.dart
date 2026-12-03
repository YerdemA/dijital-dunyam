import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/notifications/notification_planner.dart';
import 'package:dijital_dunyam/core/notifications/notification_sync_service.dart';
import 'package:dijital_dunyam/core/notifications/reminder_occurrence.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fakes.dart';

class _ListSource implements ReminderSource {
  List<ReminderOccurrence> items = [];

  /// The next this many calls throw.
  int failures = 0;

  @override
  Future<List<ReminderOccurrence>> occurrencesBetween(
    DateTime fromUtc,
    DateTime toUtc,
  ) async {
    if (failures > 0) {
      failures--;
      throw StateError('source failed');
    }
    return items;
  }
}

void main() {
  final now = DateTime.utc(2026, 12, 1, 12);
  late FakeNotificationScheduler scheduler;
  late _ListSource source;
  late NotificationSyncService service;

  ReminderOccurrence occ(String key, int minutes, {String title = 't'}) =>
      ReminderOccurrence(
        sourceKey: key,
        fireAtUtc: now.add(Duration(minutes: minutes)),
        title: title,
      );

  Future<NotificationSyncResult> sync() =>
      withClock(Clock.fixed(now), service.sync);

  setUp(() {
    scheduler = FakeNotificationScheduler();
    source = _ListSource();
    service = NotificationSyncService(
      scheduler: scheduler,
      sources: [source],
      planner: const NotificationPlanner(
        window: Duration(days: 14),
        maxPending: 2,
      ),
    );
  });

  test('schedules what is missing', () async {
    source.items = [occ('a', 10), occ('b', 20)];
    final result = await sync();
    expect(result.scheduled, 2);
    expect(scheduler.scheduled.keys, {occ('a', 10).id, occ('b', 20).id});
  });

  test('a failed run does not block later runs', () async {
    source
      ..items = [occ('a', 10)]
      ..failures = 1;
    final failed = sync();
    final next = sync(); // queued behind the failing run
    await expectLater(failed, throwsStateError);
    expect((await next).scheduled, 1);
    expect((await sync()).kept, 1);
  });

  test('second run with same data changes nothing', () async {
    source.items = [occ('a', 10)];
    await sync();
    final result = await sync();
    expect(result.scheduled, 0);
    expect(result.cancelled, 0);
    expect(result.kept, 1);
    expect(scheduler.scheduleCalls, 1);
  });

  test('cancels notifications whose source disappeared', () async {
    source.items = [occ('a', 10), occ('b', 20)];
    await sync();
    source.items = [occ('b', 20)];
    final result = await sync();
    expect(result.cancelled, 1);
    expect(scheduler.scheduled.keys, {occ('b', 20).id});
  });

  test('reschedules when the content changes but the id stays', () async {
    source.items = [occ('a', 10, title: 'old')];
    await sync();
    source.items = [occ('a', 10, title: 'new')];
    final result = await sync();
    expect(result.cancelled, 1);
    expect(result.scheduled, 1);
    expect(scheduler.scheduled[occ('a', 10).id]!.title, 'new');
  });

  test('respects maxPending (keeps the earliest)', () async {
    source.items = [occ('c', 30), occ('a', 10), occ('b', 20)];
    await sync();
    expect(scheduler.scheduled.keys, {occ('a', 10).id, occ('b', 20).id});
  });

  test('concurrent calls are serialized', () async {
    source.items = [occ('a', 10)];
    final results = await withClock(
      Clock.fixed(now),
      () => Future.wait([service.sync(), service.sync()]),
    );
    expect(results.first.scheduled, 1);
    expect(results.last.kept, 1);
    expect(scheduler.scheduleCalls, 1);
  });

  test('a failing item does not stop the others', () async {
    source.items = [occ('bad', 10), occ('good', 20)];
    scheduler.failingKeys.add('bad');
    final result = await sync();
    expect(result.failed, 1);
    expect(result.scheduled, 1);
    expect(scheduler.scheduled.keys, {occ('good', 20).id});
  });
}
