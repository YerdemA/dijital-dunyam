import 'package:dijital_dunyam/core/notifications/notification_providers.dart';
import 'package:dijital_dunyam/core/notifications/notification_scheduler.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'notification_permission_controller.g.dart';

@immutable
class NotificationPermissionState {
  const new({required this.notifications, required this.exactAlarms});

  final NotificationPermission notifications;

  /// `null` when the platform has no exact-alarm concept.
  final bool? exactAlarms;

  bool get notificationsGranted =>
      notifications == NotificationPermission.granted;
}

@riverpod
class NotificationPermissionController
    extends _$NotificationPermissionController {
  NotificationScheduler get _scheduler =>
      ref.read(notificationSchedulerProvider);

  @override
  Future<NotificationPermissionState> build() async {
    final scheduler = ref.watch(notificationSchedulerProvider);
    return NotificationPermissionState(
      notifications: await scheduler.permission(),
      exactAlarms: await scheduler.canScheduleExact(),
    );
  }

  /// Shows the system prompt; returns whether notifications are allowed.
  Future<bool> requestNotifications() async {
    final result = await _scheduler.requestPermission();
    ref.invalidateSelf();
    // Previously skipped notifications can now be scheduled.
    ref.read(notificationSyncControllerProvider.notifier).requestSync();
    return result == NotificationPermission.granted;
  }

  Future<void> requestExactAlarms() async {
    await _scheduler.requestExactPermission();
    ref.invalidateSelf();
    ref.read(notificationSyncControllerProvider.notifier).requestSync();
  }

  void refresh() => ref.invalidateSelf();
}
