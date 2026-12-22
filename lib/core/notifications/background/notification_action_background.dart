import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/notifications/notification_bootstrap.dart';
import 'package:dijital_dunyam/core/reminders/data/drift_reminder_repository.dart';
import 'package:dijital_dunyam/core/utils/release_logs.dart';
import 'package:dijital_dunyam/features/birthdays/data/drift_person_repository.dart';
import 'package:dijital_dunyam/features/calendar/data/drift_event_repository.dart';
import 'package:dijital_dunyam/features/home_widgets/data/home_widget_background.dart';
import 'package:dijital_dunyam/features/routines/data/drift_routine_repository.dart';
import 'package:dijital_dunyam/features/tasks/data/drift_task_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Android: a notification button that does not open the app ("Tamamlandı",
/// "10 dk ertele") runs here, in a background isolate, whether or not the
/// app is open. The database is shared across isolates, so an open app sees
/// the change at once.
// TODO(ios): iOS delivers actions here too once categories are set up.
@pragma('vm:entry-point')
Future<void> onBackgroundNotificationResponse(
  NotificationResponse response,
) async {
  silenceReleaseLogs();
  final action = response.actionId;
  if (action == null) return;
  final db = AppDatabase();
  try {
    final routines = DriftRoutineRepository(db, everyProject: true);
    if (!await applyNotificationAction(action, routines: routines)) return;
    // A routine marked from the notification: the widget shows it too.
    await refreshRoutineWidget(DriftRoutineRepository(db));
    final l10n = appStringsForNotifications();
    final result = await buildNotificationSyncService(
      reminders: DriftReminderRepository(db),
      events: DriftEventRepository(db, everyProject: true),
      people: DriftPersonRepository(db, everyProject: true),
      routines: routines,
      tasks: DriftTaskRepository(db, everyProject: true),
      scheduler: buildLocalScheduler(l10n),
      l10n: l10n,
    ).sync();
    debugPrint('Notification action $action, sync: $result');
  } on Object catch (e, st) {
    debugPrint('Notification action $action failed: $e\n$st');
  } finally {
    await db.close();
  }
}
