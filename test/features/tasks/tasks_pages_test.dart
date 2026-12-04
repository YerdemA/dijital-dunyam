import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_page.dart';
import 'package:dijital_dunyam/features/library/presentation/library_page.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';
import 'package:dijital_dunyam/features/tasks/data/drift_task_repository.dart';
import 'package:dijital_dunyam/features/tasks/domain/task.dart';
import 'package:dijital_dunyam/features/tasks/presentation/task_form_page.dart';
import 'package:dijital_dunyam/features/tasks/presentation/task_tile.dart';
import 'package:dijital_dunyam/features/tasks/presentation/tasks_page.dart';
import 'package:dijital_dunyam/features/today/presentation/today_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const phone = Size(400, 860);

  // Wednesday 2 December 2026, 10:00 (device zone is UTC in tests).
  final now = DateTime.utc(2026, 12, 2, 10);
  final today = DateTime.utc(2026, 12, 2);

  void tasksTest(
    String description,
    Future<void> Function(WidgetTester tester) body,
  ) {
    testWidgets(
      description,
      (tester) => withClock(Clock.fixed(now), () => body(tester)),
    );
  }

  Future<(TestDeps, DriftTaskRepository)> pump(
    WidgetTester tester, {
    Future<void> Function(DriftTaskRepository repo)? seed,
  }) async {
    final deps = TestDeps();
    // The first-reminder permission prompt is tested elsewhere.
    deps.settings.flags[SettingsFlag.notificationPromptShown] = true;
    final repo = DriftTaskRepository(deps.db);
    if (seed != null) await tester.runAsync(() => seed(repo));
    await tester.pumpAppAt(phone, deps: deps);
    return (deps, repo);
  }

  Future<void> openTasks(WidgetTester tester) async {
    await tester.tap(find.text(l10n.navLibrary));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LibraryPage.cardKey('tasks')));
    await tester.pumpAndSettle();
  }

  Future<List<Task>> all(WidgetTester tester, DriftTaskRepository repo) async {
    final open = await tester.runAsync(repo.getOpenTasks);
    final done = await tester.runAsync(() => repo.watchCompletedTasks().first);
    return [...open!, ...done!];
  }

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }

  tasksTest('empty list; typing a task adds it as undated', (tester) async {
    final (_, repo) = await pump(tester);
    await openTasks(tester);
    expect(find.text(l10n.emptyTasksMessage), findsOneWidget);

    await tester.enterText(find.byKey(TasksPage.quickAddKey), 'Süt al');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.text('Süt al'), findsOneWidget);
    expect(find.byKey(TasksPage.groupKey(TaskGroup.someday)), findsOneWidget);
    final saved = (await all(tester, repo)).single;
    expect(saved.title, 'Süt al');
    expect(saved.dueDate, isNull);
  });

  tasksTest('groups by due date; ticking off with undo', (tester) async {
    late Task due;
    final (_, repo) = await pump(
      tester,
      seed: (repo) async {
        await repo.createTask(
          title: 'Eski',
          dueDate: DateTime.utc(2026, 11, 30),
        );
        due = await repo.createTask(
          title: 'Fatura',
          dueDate: today,
          dueMinute: 14 * 60,
          priority: TaskPriority.high,
        );
        await repo.createTask(
          title: 'Sonra',
          dueDate: DateTime.utc(2026, 12, 3),
        );
      },
    );
    await openTasks(tester);
    for (final g in [TaskGroup.overdue, TaskGroup.today, TaskGroup.tomorrow]) {
      expect(find.byKey(TasksPage.groupKey(g)), findsOneWidget);
    }
    expect(find.text('Bugün · 14:00'), findsOneWidget);

    await tapKey(tester, TaskTile.checkKey(due.id));
    expect(find.text(l10n.taskCompleted), findsOneWidget);
    expect(find.byKey(TasksPage.groupKey(TaskGroup.today)), findsNothing);
    expect(find.byKey(TasksPage.completedKey), findsOneWidget);

    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(find.byKey(TasksPage.groupKey(TaskGroup.today)), findsOneWidget);
    final saved = (await all(tester, repo)).firstWhere((t) => t.id == due.id);
    expect(saved.completedAt, isNull);
  });

  tasksTest('a repeating task moves to its next date', (tester) async {
    late Task weekly;
    final (_, repo) = await pump(
      tester,
      seed: (repo) async => weekly = await repo.createTask(
        title: 'Çöp',
        dueDate: today,
        rrule: 'RRULE:FREQ=WEEKLY',
      ),
    );
    await openTasks(tester);
    await tapKey(tester, TaskTile.checkKey(weekly.id));
    expect(
      find.text(l10n.taskMovedToNext(DateTime(2026, 12, 9))),
      findsOneWidget,
    );
    final saved = (await all(tester, repo)).single;
    expect(saved.dueDate, DateTime.utc(2026, 12, 9));
    expect(saved.completedAt, isNull);
  });

  tasksTest('form: new task with priority, saved on back', (tester) async {
    final (_, repo) = await pump(tester);
    await openTasks(tester);
    await tapKey(tester, TasksPage.newTaskKey);
    expect(find.text(l10n.newTask), findsOneWidget);
    // Repeat and reminders need a date.
    expect(find.byKey(TaskFormPage.repeatKey), findsNothing);
    expect(find.byKey(TaskFormPage.timeKey), findsNothing);

    await tester.enterText(find.byKey(TaskFormPage.titleKey), 'Rapor yaz');
    await tapKey(tester, TaskFormPage.priorityKey(TaskPriority.high));
    await back(tester);

    final saved = (await all(tester, repo)).single;
    expect(saved.title, 'Rapor yaz');
    expect(saved.priority, TaskPriority.high);
    expect(find.text('Rapor yaz'), findsOneWidget);
  });

  tasksTest('form: blank title is not saved; explicit save warns', (
    tester,
  ) async {
    final (_, repo) = await pump(tester);
    await openTasks(tester);
    await tapKey(tester, TasksPage.newTaskKey);
    await tapKey(tester, TaskFormPage.saveKey);
    expect(find.text(l10n.taskTitleRequired), findsOneWidget);
    await back(tester);
    expect(await all(tester, repo), isEmpty);
  });

  tasksTest('form: editing a dated task, reminders, clearing the date', (
    tester,
  ) async {
    late Task task;
    final (_, repo) = await pump(
      tester,
      seed: (repo) async =>
          task = await repo.createTask(title: 'Doktor', dueDate: today),
    );
    await openTasks(tester);
    await tester.tap(find.text('Doktor'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.editTask), findsOneWidget);
    expect(find.byKey(TaskFormPage.repeatKey), findsOneWidget);

    await tapKey(tester, TaskFormPage.addReminderKey);
    await tapKey(tester, TaskFormPage.reminderOptionKey(0));
    expect(find.byKey(TaskFormPage.reminderKey(0)), findsOneWidget);
    await tapKey(tester, TaskFormPage.saveKey);
    var saved = (await all(tester, repo)).single;
    expect(saved.reminderMinutes, [0]);

    await tester.tap(find.text('Doktor'));
    await tester.pumpAndSettle();
    await tapKey(tester, TaskFormPage.clearDueKey);
    expect(find.byKey(TaskFormPage.repeatKey), findsNothing);
    await back(tester);
    saved = (await all(tester, repo)).single;
    expect(saved.id, task.id);
    expect(saved.dueDate, isNull);
    expect(saved.reminderMinutes, isEmpty);
  });

  tasksTest('form menu deletes with undo', (tester) async {
    final (_, repo) = await pump(
      tester,
      seed: (repo) => repo.createTask(title: 'Sil beni'),
    );
    await openTasks(tester);
    await tester.tap(find.text('Sil beni'));
    await tester.pumpAndSettle();
    await tapKey(tester, TaskFormPage.menuKey);
    await tester.tap(find.byKey(TaskFormPage.deleteKey));
    await tester.pumpAndSettle();
    expect(find.text(l10n.taskDeleted), findsOneWidget);
    expect(await all(tester, repo), isEmpty);
    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(await all(tester, repo), hasLength(1));
  });

  tasksTest('Today lists tasks due today or earlier', (tester) async {
    await pump(
      tester,
      seed: (repo) async {
        await repo.createTask(
          title: 'Gecikti',
          dueDate: DateTime.utc(2026, 12),
        );
        await repo.createTask(title: 'Bugünkü', dueDate: today);
        await repo.createTask(
          title: 'Yarınki',
          dueDate: DateTime.utc(2026, 12, 3),
        );
        await repo.createTask(title: 'Tarihsiz');
      },
    );
    expect(find.byKey(TodayPage.tasksKey), findsOneWidget);
    expect(find.text('Gecikti'), findsOneWidget);
    expect(find.text('Bugünkü'), findsOneWidget);
    expect(find.text('Yarınki'), findsNothing);
    expect(find.text('Tarihsiz'), findsNothing);
    expect(find.text(l10n.todayTasksTitle), findsOneWidget);
  });

  tasksTest('the calendar agenda shows tasks on their due date', (
    tester,
  ) async {
    await pump(
      tester,
      seed: (repo) => repo.createTask(
        title: 'Vergi',
        dueDate: DateTime.utc(2026, 12, 10),
        dueMinute: 9 * 60 + 30,
      ),
    );
    await tester.tap(find.text(l10n.navCalendar));
    await tester.pumpAndSettle();
    await tapKey(tester, CalendarPage.dayKey(DateTime.utc(2026, 12, 10)));
    expect(find.text('Vergi'), findsOneWidget);
    expect(find.text('09:30'), findsOneWidget);
  });
}
