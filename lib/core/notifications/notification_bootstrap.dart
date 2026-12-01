import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/notifications/local_notification_scheduler.dart';
import 'package:dijital_dunyam/core/notifications/notification_limits.dart';
import 'package:dijital_dunyam/core/notifications/notification_planner.dart';
import 'package:dijital_dunyam/core/notifications/notification_scheduler.dart';
import 'package:dijital_dunyam/core/notifications/notification_sync_service.dart';
import 'package:dijital_dunyam/core/reminders/data/standalone_reminder_source.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder_repository.dart';
import 'package:flutter/widgets.dart';

/// Strings for notifications built outside a widget tree (providers and the
/// Android background isolate).
// TODO(l10n): follow the device locale once more languages are added.
AppLocalizations appStringsForNotifications() =>
    lookupAppLocalizations(const Locale('tr'));

NotificationStrings notificationStringsFrom(AppLocalizations l10n) =>
    NotificationStrings(
      appName: l10n.appTitle,
      channelName: l10n.notificationChannelName,
      channelDescription: l10n.notificationChannelDescription,
    );

/// Single place that wires the notification pipeline; used by Riverpod
/// providers and by the background refresh task, so both behave the same.
NotificationSyncService buildNotificationSyncService({
  required ReminderRepository reminders,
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
      // Faz 3+: event, birthday and routine sources are added here.
    ],
  );
}
