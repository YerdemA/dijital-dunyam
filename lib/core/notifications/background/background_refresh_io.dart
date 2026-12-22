import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/notifications/notification_bootstrap.dart';
import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:dijital_dunyam/core/reminders/data/drift_reminder_repository.dart';
import 'package:dijital_dunyam/core/utils/release_logs.dart';
import 'package:dijital_dunyam/features/birthdays/data/drift_person_repository.dart';
import 'package:dijital_dunyam/features/calendar/data/drift_event_repository.dart';
import 'package:dijital_dunyam/features/routines/data/drift_routine_repository.dart';
import 'package:dijital_dunyam/features/tasks/data/drift_task_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

const String _refreshTask = 'notification-window-refresh';

/// Registers a daily task that moves the notification window forward even
/// if the app is not opened. Android only for now.
// TODO(ios): needs BGTaskScheduler setup (Info.plist + AppDelegate).
Future<void> registerBackgroundRefresh() async {
  if (!AppPlatform.supportsBackgroundTasks || !AppPlatform.isAndroid) return;

  await Workmanager().initialize(backgroundCallbackDispatcher);
  await Workmanager().registerPeriodicTask(
    _refreshTask,
    _refreshTask,
    frequency: const Duration(hours: 24),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
  );
}

@pragma('vm:entry-point')
void backgroundCallbackDispatcher() {
  silenceReleaseLogs();
  Workmanager().executeTask((task, inputData) async {
    if (task != _refreshTask) return true;
    final db = AppDatabase();
    try {
      final l10n = appStringsForNotifications();
      final service = buildNotificationSyncService(
        reminders: DriftReminderRepository(db),
        events: DriftEventRepository(db, everyProject: true),
        people: DriftPersonRepository(db, everyProject: true),
        routines: DriftRoutineRepository(db, everyProject: true),
        tasks: DriftTaskRepository(db, everyProject: true),
        scheduler: buildLocalScheduler(l10n),
        l10n: l10n,
      );
      final result = await service.sync();
      debugPrint('Background notification sync: $result');
      return true;
    } on Object catch (e, st) {
      debugPrint('Background notification sync failed: $e\n$st');
      return false;
    } finally {
      await db.close();
    }
  });
}
