import 'dart:async';

import 'package:dijital_dunyam/core/l10n/app_language.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/notifications/background/notification_action_background.dart';
import 'package:dijital_dunyam/core/notifications/local_notification_scheduler.dart';
import 'package:dijital_dunyam/core/notifications/notification_limits.dart';
import 'package:dijital_dunyam/core/notifications/notification_look.dart';
import 'package:dijital_dunyam/core/notifications/notification_planner.dart';
import 'package:dijital_dunyam/core/notifications/notification_scheduler.dart';
import 'package:dijital_dunyam/core/notifications/notification_sync_service.dart';
import 'package:dijital_dunyam/core/reminders/data/standalone_reminder_source.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder_repository.dart';
import 'package:dijital_dunyam/features/birthdays/data/birthday_reminder_source.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person_repository.dart';
import 'package:dijital_dunyam/features/calendar/data/event_reminder_source.dart';
import 'package:dijital_dunyam/features/calendar/domain/event_repository.dart';
import 'package:dijital_dunyam/features/routines/data/routine_notifications.dart';
import 'package:dijital_dunyam/features/routines/domain/routine_repository.dart';
import 'package:dijital_dunyam/features/tasks/data/task_reminder_source.dart';
import 'package:dijital_dunyam/features/tasks/domain/task_repository.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Strings for notifications built outside a widget tree (providers and the
/// Android background isolate).
// Follows the language choice (AppLocales); background isolates use the
// device language.
AppLocalizations appStringsForNotifications() {
  // Notification bodies format dates; outside the widget tree (background
  // isolate) nobody else loads the locale data. Loading is synchronous.
  final locale = AppLocales.current;
  unawaited(initializeDateFormatting(locale.languageCode));
  return lookupAppLocalizations(locale);
}

NotificationStrings notificationStringsFrom(AppLocalizations l10n) =>
    NotificationStrings(
      appName: l10n.appTitle,
      channels: {
        NotificationModule.reminder: NotificationChannelText(
          l10n.notificationChannelName,
          l10n.notificationChannelDescription,
        ),
        NotificationModule.event: NotificationChannelText(
          l10n.notificationChannelEvents,
          l10n.notificationChannelEventsDescription,
        ),
        NotificationModule.birthday: NotificationChannelText(
          l10n.notificationChannelBirthdays,
          l10n.notificationChannelBirthdaysDescription,
        ),
        NotificationModule.routine: NotificationChannelText(
          l10n.notificationChannelRoutines,
          l10n.notificationChannelRoutinesDescription,
        ),
        NotificationModule.task: NotificationChannelText(
          l10n.notificationChannelTasks,
          l10n.notificationChannelTasksDescription,
        ),
      },
    );

/// The OS scheduler, the same in every isolate: Android keeps the background
/// handler registered whichever isolate initializes the plugin.
LocalNotificationScheduler buildLocalScheduler(
  AppLocalizations l10n, {
  void Function(String action)? onAction,
}) => LocalNotificationScheduler(
  strings: notificationStringsFrom(l10n),
  onAction: onAction,
  backgroundHandler: onBackgroundNotificationResponse,
);

/// Applies a notification button (or ignores a plain tap); returns whether
/// data changed.
Future<bool> applyNotificationAction(
  String action, {
  required RoutineRepository routines,
}) => RoutineNotificationActions.apply(routines, action);

/// Single place that wires the notification pipeline; used by Riverpod
/// providers and by the background refresh task, so both behave the same.
NotificationSyncService buildNotificationSyncService({
  required ReminderRepository reminders,
  required EventRepository events,
  required PersonRepository people,
  required RoutineRepository routines,
  required TaskRepository tasks,
  required NotificationScheduler scheduler,
  required AppLocalizations l10n,
}) {
  return NotificationSyncService(
    scheduler: scheduler,
    planner: NotificationPlanner(
      window: NotificationLimits.window,
      maxPending: NotificationLimits.maxPending,
    ),
    sources: [
      StandaloneReminderSource(
        reminders,
        defaultTitle: l10n.reminderDefaultTitle,
      ),
      EventReminderSource(events, l10n),
      BirthdayReminderSource(people, l10n),
      RoutineReminderSource(routines, l10n),
      TaskReminderSource(tasks, l10n),
    ],
  );
}
