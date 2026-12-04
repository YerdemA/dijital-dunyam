import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/notifications/notification_bootstrap.dart';
import 'package:dijital_dunyam/core/reminders/data/drift_reminder_repository.dart';
import 'package:dijital_dunyam/core/reminders/data/source_reminders.dart';
import 'package:dijital_dunyam/core/utils/time_zones.dart';
import 'package:dijital_dunyam/features/birthdays/data/drift_person_repository.dart';
import 'package:dijital_dunyam/features/calendar/data/drift_event_repository.dart';
import 'package:dijital_dunyam/features/routines/data/drift_routine_repository.dart';
import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:dijital_dunyam/features/tasks/data/drift_task_repository.dart';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fakes.dart';

void main() {
  setUpAll(TimeZones.initDatabase);

  test('the wired pipeline schedules events, birthdays and routines', () async {
    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    addTearDown(db.close);
    final events = DriftEventRepository(db);
    final people = DriftPersonRepository(db);
    final routines = DriftRoutineRepository(db);
    final scheduler = FakeNotificationScheduler();
    final service = buildNotificationSyncService(
      reminders: DriftReminderRepository(db),
      events: events,
      people: people,
      routines: routines,
      tasks: DriftTaskRepository(db),
      scheduler: scheduler,
      l10n: appStringsForNotifications(),
    );

    final start = DateTime.utc(2026, 12, 3, 9);
    await events.createEvent(
      title: 'Toplantı',
      allDay: false,
      start: start,
      end: start.add(const Duration(hours: 1)),
      timeZone: 'UTC',
      reminderMinutes: [15],
    );
    await people.createPerson(name: 'Ayşe', month: 12, day: 5);
    await routines.createRoutine(
      name: 'İlaç',
      startDate: DateTime.utc(2026, 12, 3),
      frequency: RoutineFrequency.interval,
      intervalDays: 30,
      times: [600],
    );

    final result = await withClock(
      Clock.fixed(DateTime.utc(2026, 12, 2, 12)),
      service.sync,
    );
    expect(result.scheduled, 3);
    expect(
      scheduler.scheduled.values.map((o) => o.sourceKey.split(':').first),
      unorderedEquals(['event', 'birthday', 'routine']),
    );
  });

  test('reminder offsets are capped at four weeks', () {
    expect(SourceReminders.normalize([SourceReminders.maxMinutesBefore]), [
      SourceReminders.maxMinutesBefore,
    ]);
    expect(
      () => SourceReminders.normalize([SourceReminders.maxMinutesBefore + 1]),
      throwsArgumentError,
    );
  });
}
