import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/notifications/notification_bootstrap.dart';
import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:dijital_dunyam/core/reminders/data/drift_reminder_repository.dart';
import 'package:dijital_dunyam/core/utils/release_logs.dart';
import 'package:dijital_dunyam/features/birthdays/data/drift_person_repository.dart';
import 'package:dijital_dunyam/features/calendar/data/drift_event_repository.dart';
import 'package:dijital_dunyam/features/home_widgets/data/home_widget_bridge.dart';
import 'package:dijital_dunyam/features/home_widgets/domain/home_widget_snapshot.dart';
import 'package:dijital_dunyam/features/routines/data/drift_routine_repository.dart';
import 'package:dijital_dunyam/features/routines/domain/routine_repository.dart';
import 'package:dijital_dunyam/features/tasks/data/drift_task_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';

/// Registers [onHomeWidgetTap] for taps on widget rows (Android).
Future<void> registerHomeWidgetTaps() async {
  if (!AppPlatform.supportsHomeWidgets) return;
  try {
    await HomeWidget.registerInteractivityCallback(onHomeWidgetTap);
  } on Object catch (e) {
    debugPrint('Registering widget taps failed: $e');
  }
}

/// Today's routine rows, rewritten after a routine changed outside the app
/// (widget tap, notification button).
Future<void> refreshRoutineWidget(RoutineRepository routines) async {
  if (!AppPlatform.supportsHomeWidgets) return;
  try {
    final now = clock.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    final rows = HomeWidgetSnapshot.routinesFor(
      await routines.getRoutines(),
      await routines.getChecks(from: today, to: today),
      today,
    );
    final stored = await HomeWidget.getWidgetData<String>('date');
    // A new day: the Today widget's rows are old, its date tells it so.
    if (stored != HomeWidgetSnapshot.dayKey(today)) return;
    await PluginHomeWidgets.save(HomeWidgetSnapshot.routineData(rows, today));
    await PluginHomeWidgets.redraw();
  } on Object catch (e) {
    debugPrint('Refreshing the routine widget failed: $e');
  }
}

/// A routine row was tapped on the home screen: marks it without opening
/// the app, then updates the widget and the notification window.
@pragma('vm:entry-point')
Future<void> onHomeWidgetTap(Uri? uri) async {
  silenceReleaseLogs();
  final toggle = HomeWidgetLinks.toggleOf(uri);
  if (toggle == null) return;
  final db = AppDatabase();
  try {
    final routines = DriftRoutineRepository(db);
    await routines.setDone(
      toggle.id,
      toggle.day,
      toggle.slot,
      done: toggle.done,
    );
    await refreshRoutineWidget(routines);
    final l10n = appStringsForNotifications();
    await buildNotificationSyncService(
      reminders: DriftReminderRepository(db),
      events: DriftEventRepository(db, everyProject: true),
      people: DriftPersonRepository(db, everyProject: true),
      routines: DriftRoutineRepository(db, everyProject: true),
      tasks: DriftTaskRepository(db, everyProject: true),
      scheduler: buildLocalScheduler(l10n),
      l10n: l10n,
    ).sync();
  } on Object catch (e, st) {
    debugPrint('Widget tap $uri failed: $e\n$st');
  } finally {
    await db.close();
  }
}
