import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/notifications/notification_bootstrap.dart';
import 'package:dijital_dunyam/core/reminders/data/drift_reminder_repository.dart';
import 'package:dijital_dunyam/core/utils/time_zones.dart';
import 'package:dijital_dunyam/features/birthdays/data/drift_person_repository.dart';
import 'package:dijital_dunyam/features/calendar/data/drift_event_repository.dart';
import 'package:dijital_dunyam/features/routines/data/drift_routine_repository.dart';
import 'package:dijital_dunyam/features/routines/data/routine_notifications.dart';
import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:dijital_dunyam/features/tasks/data/drift_task_repository.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../helpers/fakes.dart';

void main() {
  setUpAll(TimeZones.initDatabase);

  final l10n = appStringsForNotifications();
  late AppDatabase db;
  late DriftRoutineRepository repo;
  final dec2 = DateTime.utc(2026, 12, 2);
  final dec3 = DateTime.utc(2026, 12, 3);

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    repo = DriftRoutineRepository(db);
  });

  tearDown(() => db.close());

  RoutineReminderSource source(String zone) =>
      RoutineReminderSource(repo, l10n, viewer: () => tz.getLocation(zone));

  group('keys and action ids', () {
    test('slot key round-trips', () {
      final ref = RoutineSlotRef(routineId: 'abc', day: dec2, slot: 480);
      expect(ref.key, 'routine:abc:2026-12-02:480');
      expect(RoutineSlotRef.tryParse(ref.key), ref);
      final untimed = RoutineSlotRef(routineId: 'abc', day: dec2, slot: -1);
      expect(RoutineSlotRef.tryParse(untimed.key), untimed);
    });

    test('anything else is rejected', () {
      for (final key in [
        'event:abc:10',
        'routine:abc:2026-12-02',
        'routine::2026-12-02:480',
        'routine:abc:2026-13-02:480',
        'routine:abc:2026-02-30:480',
        'routine:abc:2026-12-02:x',
      ]) {
        expect(RoutineSlotRef.tryParse(key), isNull, reason: key);
      }
    });

    test('action ids decode; payloads and unknown actions do not', () {
      final ref = RoutineSlotRef(routineId: 'abc', day: dec2, slot: 480);
      final done = RoutineNotificationActions.encode('done', ref);
      expect(RoutineNotificationActions.decode(done), (
        action: 'done',
        ref: ref,
      ));
      expect(RoutineNotificationActions.decode('open|${ref.key}'), isNull);
      // A tapped notification reports its fingerprint payload.
      expect(
        RoutineNotificationActions.decode(
          'routine:abc:2026-12-02:480|2026-12-02T05:00:00.000Z|123',
        ),
        isNull,
      );
    });
  });

  group('source', () {
    test('each time of each due day, with both buttons', () async {
      final r = await repo.createRoutine(
        name: 'İlaç',
        startDate: dec2,
        times: [480, 1200],
      );
      final list = await source('Europe/Istanbul').occurrencesBetween(
        DateTime.utc(2026, 12, 2, 4),
        DateTime.utc(2026, 12, 3, 21),
      );
      expect(list.map((o) => o.fireAtUtc), [
        DateTime.utc(2026, 12, 2, 5),
        DateTime.utc(2026, 12, 2, 17),
        DateTime.utc(2026, 12, 3, 5),
        DateTime.utc(2026, 12, 3, 17),
      ]);
      final first = list.first;
      expect(first.sourceKey, 'routine:${r.id}:2026-12-02:480');
      expect(first.title, 'İlaç');
      expect(first.body, '08:00 rutini');
      expect(first.actions.map((a) => a.label), ['Tamamlandı', '10 dk ertele']);
      expect(first.actions.first.id, 'done|${first.sourceKey}');
    });

    test(
      'skips done slots, finished days, untimed and silent routines',
      () async {
        final r = await repo.createRoutine(
          name: 'Su',
          startDate: dec2,
          times: [480, 1200],
        );
        await repo.createRoutine(name: 'Saatsiz', startDate: dec2);
        await repo.createRoutine(
          name: 'Sessiz',
          startDate: dec2,
          times: [600],
          remind: false,
        );
        await repo.setDone(r.id, dec2, 480, done: true);
        // Two checks on 3 Dec (one for an old time) finish that day.
        await repo.setDone(r.id, dec3, 540, done: true);
        await repo.setDone(r.id, dec3, 1200, done: true);

        final list = await source('UTC').occurrencesBetween(
          DateTime.utc(2026, 12, 2),
          DateTime.utc(2026, 12, 3, 23, 59),
        );
        expect(list.map((o) => o.fireAtUtc), [DateTime.utc(2026, 12, 2, 20)]);
      },
    );

    test('only on due days', () async {
      // Wed 2 Dec; due on Mondays and Thursdays.
      await repo.createRoutine(
        name: 'Spor',
        startDate: dec2,
        frequency: RoutineFrequency.weekdays,
        weekdays: [DateTime.monday, DateTime.thursday],
        times: [1080],
      );
      final list = await source('UTC')
          .occurrencesBetween(dec2, DateTime.utc(2026, 12, 8));
      expect(list.map((o) => o.fireAtUtc), [
        DateTime.utc(2026, 12, 3, 18),
        DateTime.utc(2026, 12, 7, 18),
      ]);
    });

    test('a snoozed slot fires again at the snooze time', () async {
      final r = await repo.createRoutine(
        name: 'İlaç',
        startDate: dec2,
        times: [1435],
      );
      // Snoozed at 23:55 on 2 Dec → 00:05 on 3 Dec.
      final until = DateTime.utc(2026, 12, 3, 0, 5);
      await repo.snooze(r.id, dec2, 1435, until);
      final list = await source('UTC').occurrencesBetween(
        DateTime.utc(2026, 12, 3),
        DateTime.utc(2026, 12, 3, 12),
      );
      expect(list.single.fireAtUtc, until);
      expect(list.single.body, 'Ertelendi · 23:55 rutini');
      expect(list.single.sourceKey, 'routine:${r.id}:2026-12-02:1435');

      await repo.setDone(r.id, dec2, 1435, done: true);
      expect(
        await source('UTC').occurrencesBetween(
          DateTime.utc(2026, 12, 3),
          DateTime.utc(2026, 12, 3, 12),
        ),
        isEmpty,
      );
    });

    test('wall-clock time across the DST change', () async {
      await repo.createRoutine(
        name: 'Yürüyüş',
        startDate: DateTime.utc(2026, 3, 28),
        times: [480],
      );
      final list = await source('Europe/Berlin').occurrencesBetween(
        DateTime.utc(2026, 3, 28),
        DateTime.utc(2026, 3, 29, 12),
      );
      expect(list.map((o) => o.fireAtUtc), [
        DateTime.utc(2026, 3, 28, 7),
        DateTime.utc(2026, 3, 29, 6),
      ]);
    });
  });

  group('apply', () {
    final now = DateTime.utc(2026, 12, 2, 5, 1);

    test('done marks the slot; snooze sets 10 minutes later', () async {
      final r = await repo.createRoutine(
        name: 'İlaç',
        startDate: dec2,
        times: [480, 1200],
      );
      final morning = RoutineSlotRef(routineId: r.id, day: dec2, slot: 480);
      final evening = RoutineSlotRef(routineId: r.id, day: dec2, slot: 1200);
      await withClock(Clock.fixed(now), () async {
        expect(
          await RoutineNotificationActions.apply(
            repo,
            RoutineNotificationActions.encode('done', morning),
          ),
          isTrue,
        );
        expect(
          await RoutineNotificationActions.apply(
            repo,
            RoutineNotificationActions.encode('snooze', evening),
          ),
          isTrue,
        );
      });
      final checks = await repo.getChecks();
      expect(checks.first.completedAt, now);
      expect(checks.last.completedAt, isNull);
      expect(checks.last.snoozedUntil, now.add(const Duration(minutes: 10)));
    });

    test('ignores payloads and deleted routines', () async {
      final r = await repo.createRoutine(
        name: 'İlaç',
        startDate: dec2,
        times: [480],
      );
      final ref = RoutineSlotRef(routineId: r.id, day: dec2, slot: 480);
      expect(await RoutineNotificationActions.apply(repo, ref.key), isFalse);
      await repo.deleteRoutine(r.id);
      expect(
        await RoutineNotificationActions.apply(
          repo,
          RoutineNotificationActions.encode('done', ref),
        ),
        isFalse,
      );
      expect(await repo.getChecks(), isEmpty);
    });

    test(
      'pressing "Tamamlandı" cancels the slot and snooze reschedules',
      () async {
        final r = await repo.createRoutine(
          name: 'İlaç',
          startDate: dec2,
          times: [480, 1200],
        );
        final scheduler = FakeNotificationScheduler();
        final service = buildNotificationSyncService(
          reminders: DriftReminderRepository(db),
          events: DriftEventRepository(db),
          people: DriftPersonRepository(db),
          routines: repo,
          tasks: DriftTaskRepository(db),
          scheduler: scheduler,
          l10n: l10n,
        );
        Future<void> at(DateTime t, Future<void> Function() body) =>
            withClock(Clock.fixed(t), body);

        // 07:00 UTC device zone in tests.
        await at(DateTime.utc(2026, 12, 2, 7), () async {
          final first = await service.sync();
          // 2 slots × 14 days (+ the 15th morning is outside the window).
          expect(first.scheduled, 28);
          final evening = RoutineSlotRef(
            routineId: r.id,
            day: dec2,
            slot: 1200,
          );
          await applyNotificationAction(
            RoutineNotificationActions.encode('done', evening),
            routines: repo,
          );
          final second = await service.sync();
          expect(second.cancelled, 1);
        });

        final morning = RoutineSlotRef(routineId: r.id, day: dec3, slot: 480);
        await at(DateTime.utc(2026, 12, 3, 8), () async {
          await applyNotificationAction(
            RoutineNotificationActions.encode('snooze', morning),
            routines: repo,
          );
          await service.sync();
        });
        expect(
          scheduler.scheduled.values.any(
            (o) =>
                o.sourceKey == morning.key &&
                o.fireAtUtc == DateTime.utc(2026, 12, 3, 8, 10),
          ),
          isTrue,
        );
      },
    );
  });

  test('a weekly goal says how many are left and stops once met', () async {
    final r = await repo.createRoutine(
      name: 'Spor',
      startDate: DateTime.utc(2026, 11, 30),
      frequency: RoutineFrequency.timesPerWeek,
      intervalDays: 2,
      times: [1080],
    );
    await repo.setDone(r.id, DateTime.utc(2026, 11, 30), 1080, done: true);
    var list = await source('UTC')
        .occurrencesBetween(dec2, DateTime.utc(2026, 12, 3, 23));
    expect(list.map((o) => o.body), [
      l10n.routineReminderWeekLeft(1),
      l10n.routineReminderWeekLeft(1),
    ]);
    await repo.setDone(r.id, dec2, 1080, done: true);
    list = await source('UTC')
        .occurrencesBetween(dec2, DateTime.utc(2026, 12, 6, 23));
    expect(list, isEmpty);
  });
}
