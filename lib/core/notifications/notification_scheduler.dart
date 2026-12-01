import 'package:dijital_dunyam/core/notifications/reminder_occurrence.dart';

enum NotificationPermission {
  granted,
  denied,

  /// Not determined (e.g. Android 13+ before the first request).
  unknown,
}

/// The only entry point for OS notifications (CLAUDE.md "Bildirimler").
abstract interface class NotificationScheduler {
  /// Idempotent; safe to call many times.
  Future<void> initialize();

  Future<NotificationPermission> permission();

  /// Shows the system prompt where the platform has one. Returns the result.
  Future<NotificationPermission> requestPermission();

  /// Android 12+: exact alarms. `null` when not applicable on the platform.
  Future<bool?> canScheduleExact();

  /// Opens the system screen to allow exact alarms (Android). Returns the
  /// new state, `null` when not applicable.
  Future<bool?> requestExactPermission();

  Future<void> schedule(ReminderOccurrence occurrence);

  Future<void> cancel(int id);

  /// Pending scheduled notifications: id -> payload (fingerprint).
  Future<Map<int, String?>> pending();
}
