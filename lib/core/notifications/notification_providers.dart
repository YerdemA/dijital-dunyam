import 'dart:async';

import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/core/notifications/local_notification_scheduler.dart';
import 'package:dijital_dunyam/core/notifications/notification_bootstrap.dart';
import 'package:dijital_dunyam/core/notifications/notification_scheduler.dart';
import 'package:dijital_dunyam/core/notifications/notification_sync_service.dart';
import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:dijital_dunyam/features/birthdays/data/birthdays_providers.dart';
import 'package:dijital_dunyam/features/calendar/data/calendar_providers.dart';
import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/widgets.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'notification_providers.g.dart';

@Riverpod(keepAlive: true)
NotificationScheduler notificationScheduler(Ref ref) =>
    LocalNotificationScheduler(
      strings: notificationStringsFrom(appStringsForNotifications()),
    );

@Riverpod(keepAlive: true)
NotificationSyncService notificationSyncService(Ref ref) =>
    buildNotificationSyncService(
      reminders: ref.watch(reminderRepositoryProvider),
      events: ref.watch(eventRepositoryProvider),
      people: ref.watch(personRepositoryProvider),
      scheduler: ref.watch(notificationSchedulerProvider),
      l10n: appStringsForNotifications(),
    );

/// Keeps OS notifications in sync with the data. Triggers:
/// (a) any reminder, event or person change (debounced), (b) app start and
/// resume,
/// (c) every few hours while a desktop app stays open. Android also runs a
/// daily background refresh (see `background_refresh_io.dart`) and the
/// plugin restores alarms after reboot.
@Riverpod(keepAlive: true)
class NotificationSyncController extends _$NotificationSyncController {
  static const Duration debounce = Duration(milliseconds: 300);
  static const Duration desktopRefresh = Duration(hours: 6);

  Timer? _debounceTimer;

  @override
  NotificationSyncResult? build() {
    final changes = ref
        .watch(reminderRepositoryProvider)
        .watchAll()
        .listen((_) => requestSync());
    // Event and person edits (times, deletes) change occurrences without
    // touching reminder rows.
    final db = ref.watch(appDatabaseProvider);
    final sources = db
        .tableUpdates(TableUpdateQuery.onAllTables([db.events, db.people]))
        .listen((_) => requestSync());
    final lifecycle = AppLifecycleListener(onResume: requestSync);
    final periodic = AppPlatform.isDesktop
        ? Timer.periodic(desktopRefresh, (_) => requestSync())
        : null;

    ref.onDispose(() {
      _debounceTimer?.cancel();
      periodic?.cancel();
      lifecycle.dispose();
      unawaited(changes.cancel());
      unawaited(sources.cancel());
    });
    return null;
  }

  /// Schedules a sync shortly; bursts of changes collapse into one run.
  void requestSync() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(debounce, () => unawaited(_run()));
  }

  Future<void> _run() async {
    try {
      final result = await ref.read(notificationSyncServiceProvider).sync();
      state = result;
      debugPrint('Notification sync: $result');
    } on Object catch (e, st) {
      debugPrint('Notification sync failed: $e\n$st');
    }
  }
}
