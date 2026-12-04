import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/notifications/notification_bootstrap.dart';
import 'package:dijital_dunyam/core/utils/time_zones.dart';
import 'package:dijital_dunyam/features/tasks/data/drift_task_repository.dart';
import 'package:dijital_dunyam/features/tasks/data/task_reminder_source.dart';
import 'package:dijital_dunyam/features/tasks/domain/task.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/timezone.dart' as tz;

void main() {
  late AppDatabase db;
  late DriftTaskRepository repo;
  final t0 = DateTime.utc(2026, 12, 2, 9);
  final dec10 = DateTime.utc(2026, 12, 10);

  setUpAll(TimeZones.initDatabase);

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    repo = DriftTaskRepository(db);
  });

  tearDown(() => db.close());

  Future<T> at<T>(int minutes, Future<T> Function() body) =>
      withClock(Clock.fixed(t0.add(Duration(minutes: minutes))), body);

  group('TaskSchedule', () {
    Task task({DateTime? due, int? minute, String? rrule}) => Task(
      id: 't',
      title: 'x',
      createdAt: t0,
      updatedAt: t0,
      dueDate: due,
      dueMinute: minute,
      rrule: rrule,
    );

    test('due wall time: the minute, or the reminder hour', () {
      expect(TaskSchedule.dueWall(task()), isNull);
      expect(
        TaskSchedule.dueWall(task(due: dec10, minute: 14 * 60 + 30)),
        DateTime.utc(2026, 12, 10, 14, 30),
      );
      expect(
        TaskSchedule.dueWall(task(due: dec10)),
        DateTime.utc(2026, 12, 10, 9),
      );
      final istanbul = tz.getLocation('Europe/Istanbul');
      expect(
        TaskSchedule.dueInstant(task(due: dec10, minute: 600), istanbul),
        DateTime.utc(2026, 12, 10, 7),
      );
    });

    test('next due date follows the rule and ends with it', () {
      expect(TaskSchedule.nextDue(task(due: dec10)), isNull);
      expect(
        TaskSchedule.nextDue(task(due: dec10, rrule: 'RRULE:FREQ=WEEKLY')),
        DateTime.utc(2026, 12, 17),
      );
      expect(
        TaskSchedule.nextDue(
          task(due: DateTime.utc(2027, 1, 31), rrule: 'RRULE:FREQ=MONTHLY'),
        ),
        DateTime.utc(2027, 3, 31),
      );
      expect(
        TaskSchedule.nextDue(
          task(due: dec10, rrule: 'RRULE:FREQ=DAILY;UNTIL=20261210T000000Z'),
        ),
        isNull,
      );
    });

    test('groups by due date', () {
      final today = DateTime.utc(2026, 12, 2);
      expect(TaskGroup.of(task(), today), TaskGroup.someday);
      expect(
        TaskGroup.of(task(due: DateTime.utc(2026, 12)), today),
        TaskGroup.overdue,
      );
      expect(TaskGroup.of(task(due: today), today), TaskGroup.today);
      expect(
        TaskGroup.of(task(due: DateTime.utc(2026, 12, 3)), today),
        TaskGroup.tomorrow,
      );
      expect(TaskGroup.of(task(due: dec10), today), TaskGroup.upcoming);
      expect(
        TaskSchedule.isOverdue(task(due: DateTime.utc(2026, 12)), today),
        isTrue,
      );
    });
  });

  test('create trims, keeps fields and reminders; validation', () async {
    final t = await at(
      0,
      () => repo.createTask(
        title: '  Faturayı öde ',
        note: '  ',
        dueDate: dec10,
        dueMinute: 600,
        priority: TaskPriority.high,
        reminderMinutes: [60, 0, 60],
      ),
    );
    expect(t.title, 'Faturayı öde');
    expect(t.note, isNull);
    expect(t.reminderMinutes, [0, 60]);
    final loaded = (await repo.getTask(t.id))!;
    expect(loaded.dueDate, dec10);
    expect(loaded.dueMinute, 600);
    expect(loaded.priority, TaskPriority.high);
    expect(loaded.reminderMinutes, [0, 60]);
    expect(loaded.createdAt, t0);

    // Undated tasks keep no reminders.
    final undated = await repo.createTask(
      title: 'Kitap',
      reminderMinutes: [10],
    );
    expect((await repo.getTask(undated.id))!.reminderMinutes, isEmpty);

    expect(() => repo.createTask(title: ' '), throwsArgumentError);
    expect(
      () => repo.createTask(title: 'x', dueDate: DateTime.utc(2026, 12, 10, 3)),
      throwsArgumentError,
    );
    expect(
      () => repo.createTask(title: 'x', dueMinute: 60),
      throwsArgumentError,
    );
    expect(
      () => repo.createTask(title: 'x', dueDate: dec10, dueMinute: 1440),
      throwsArgumentError,
    );
    expect(
      () => repo.createTask(title: 'x', rrule: 'RRULE:FREQ=DAILY'),
      throwsArgumentError,
    );
    expect(
      () => repo.createTask(title: 'x', dueDate: dec10, rrule: 'nope'),
      throwsArgumentError,
    );
  });

  test('open tasks: by date, untimed first, priority, undated last', () async {
    Future<void> add(
      String title, {
      DateTime? due,
      int? minute,
      TaskPriority priority = TaskPriority.none,
    }) => repo.createTask(
      title: title,
      dueDate: due,
      dueMinute: minute,
      priority: priority,
    );
    await at(0, () => add('undated'));
    await at(1, () => add('dec10 14:00', due: dec10, minute: 840));
    await at(2, () => add('dec10', due: dec10));
    await at(3, () => add('dec3', due: DateTime.utc(2026, 12, 3)));
    await at(
      4,
      () => add('dec10 urgent', due: dec10, priority: TaskPriority.high),
    );

    expect((await repo.getOpenTasks()).map((t) => t.title), [
      'dec3',
      'dec10 urgent',
      'dec10',
      'dec10 14:00',
      'undated',
    ]);
  });

  test('complete, reopen, undo and repeating tasks', () async {
    final once = await repo.createTask(title: 'Tek', dueDate: dec10);
    final weekly = await repo.createTask(
      title: 'Çöp',
      dueDate: dec10,
      rrule: 'RRULE:FREQ=WEEKLY;COUNT=2',
    );

    final before = await at(5, () => repo.completeTask(once.id));
    expect(before!.completedAt, isNull);
    final done = (await repo.getTask(once.id))!;
    expect(done.completedAt, t0.add(const Duration(minutes: 5)));
    expect((await repo.getOpenTasks()).map((t) => t.id), [weekly.id]);
    expect((await repo.watchCompletedTasks().first).map((t) => t.id), [
      once.id,
    ]);

    await repo.reopenTask(once.id);
    expect((await repo.getTask(once.id))!.completedAt, isNull);
    await repo.completeTask(once.id);
    // Undo restores the earlier copy.
    await repo.updateTask(before);
    expect((await repo.getTask(once.id))!.completedAt, isNull);

    // A repeating task moves on until the rule ends.
    await repo.completeTask(weekly.id);
    var w = (await repo.getTask(weekly.id))!;
    expect(w.dueDate, DateTime.utc(2026, 12, 17));
    expect(w.rrule, 'RRULE:FREQ=WEEKLY;COUNT=1');
    expect(w.completedAt, isNull);
    await repo.completeTask(weekly.id);
    w = (await repo.getTask(weekly.id))!;
    expect(w.dueDate, DateTime.utc(2026, 12, 17));
    expect(w.completedAt, isNotNull);
  });

  test('due between, search, delete and restore', () async {
    final a = await repo.createTask(title: 'Süt al', dueDate: dec10);
    await repo.createTask(
      title: 'Ekmek al',
      dueDate: DateTime.utc(2026, 12, 20),
    );
    await repo.createTask(title: 'Süt kutusu');

    final due = await repo
        .watchTasksDueBetween(DateTime.utc(2026, 12, 9), dec10)
        .first;
    expect(due.map((t) => t.id), [a.id]);
    expect(await repo.searchTasks('süt').first, hasLength(2));
    expect(await repo.searchTasks('  ').first, isEmpty);

    await repo.deleteTask(a.id);
    expect(await repo.getTask(a.id), isNull);
    expect(await repo.searchTasks('süt al').first, isEmpty);
    await repo.restoreTask(a.id);
    expect((await repo.getTask(a.id))!.title, 'Süt al');
  });

  test('edits mark the row for upload', () async {
    final t = await repo.createTask(title: 'x');
    await db.customUpdate('UPDATE tasks SET is_dirty = 0');
    await at(10, () => repo.updateTask(t.copyWith(title: 'y')));
    final row = await db.select(db.tasks).getSingle();
    expect(row.isDirty, isTrue);
    expect(await db.hasUserData(), isTrue);
  });

  group('reminders', () {
    late AppLocalizations l10n;
    setUpAll(() => l10n = appStringsForNotifications());

    test('open dated tasks fire before their due time', () async {
      final source = TaskReminderSource(repo, l10n, viewer: () => tz.UTC);
      final timed = await repo.createTask(
        title: 'Toplantı notları',
        dueDate: dec10,
        dueMinute: 14 * 60,
        reminderMinutes: [0, 60 * 24],
      );
      await repo.createTask(
        title: 'Gün içinde',
        dueDate: dec10,
        reminderMinutes: [0],
      );
      final done = await repo.createTask(
        title: 'Bitti',
        dueDate: dec10,
        reminderMinutes: [0],
      );
      await repo.completeTask(done.id);

      final list = await source.occurrencesBetween(
        DateTime.utc(2026, 12, 9),
        DateTime.utc(2026, 12, 11),
      );
      final byKey = {for (final o in list) o.sourceKey: o};
      expect(byKey.keys, hasLength(3));
      expect(
        byKey['task:${timed.id}:0']!.fireAtUtc,
        DateTime.utc(2026, 12, 10, 14),
      );
      expect(
        byKey['task:${timed.id}:0']!.body,
        l10n.taskReminderAt(DateTime(2026, 12, 10, 14)),
      );
      expect(
        byKey['task:${timed.id}:1440']!.fireAtUtc,
        DateTime.utc(2026, 12, 9, 14),
      );
      final untimed = list.firstWhere((o) => o.title == 'Gün içinde');
      expect(untimed.fireAtUtc, DateTime.utc(2026, 12, 10, 9));
      expect(untimed.body, l10n.taskReminderToday);

      // Outside the window: nothing.
      expect(
        await source.occurrencesBetween(
          DateTime.utc(2026, 12, 11),
          DateTime.utc(2026, 12, 12),
        ),
        isEmpty,
      );
    });
  });
}
