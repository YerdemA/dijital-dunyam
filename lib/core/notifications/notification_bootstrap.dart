import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/notifications/local_notification_scheduler.dart';
import 'package:dijital_dunyam/core/notifications/notification_limits.dart';
import 'package:dijital_dunyam/core/notifications/notification_planner.dart';
import 'package:dijital_dunyam/core/notifications/notification_scheduler.dart';
import 'package:dijital_dunyam/core/notifications/notification_sync_service.dart';
import 'package:dijital_dunyam/core/reminders/data/standalone_reminder_source.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder_repository.dart';
import 'package:dijital_dunyam/features/birthdays/data/birthday_reminder_source.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person_repository.dart';
import 'package:dijital_dunyam/features/calendar/data/event_reminder_source.dart';
import 'package:dijital_dunyam/features/calendar/domain/event_repository.dart';
import 'package:flutter/widgets.dart';
import 'package:intl/date_symbol_data_local.dart';

/// Strings for notifications built outside a widget tree (providers and the
/// Android background isolate).
// TODO(l10n): follow the device locale once more languages are added.
AppLocalizations appStringsForNotifications() {
  // Notification bodies format dates; outside the widget tree (background
  // isolate) nobody else loads the locale data. Loading is synchronous.
  unawaited(initializeDateFormatting('tr'));
  return lookupAppLocalizations(const Locale('tr'));
}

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
  required EventRepository events,
  required PersonRepository people,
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
      // Faz 4: the routine source is added here.
    ],
  );
}
