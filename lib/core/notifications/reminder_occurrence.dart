import 'package:dijital_dunyam/core/notifications/notification_id.dart';
import 'package:dijital_dunyam/core/notifications/notification_look.dart';
import 'package:flutter/foundation.dart';

/// A button on a notification. [id] comes back to the app when pressed
/// (see `applyNotificationAction`), so it carries everything needed to act.
@immutable
class ReminderAction {
  const new(this.id, this.label);

  final String id;
  final String label;

  @override
  bool operator ==(Object other) =>
      other is ReminderAction && other.id == id && other.label == label;

  @override
  int get hashCode => Object.hash(id, label);
}

/// One concrete moment a notification should fire, produced by a
/// [ReminderSource].
@immutable
class ReminderOccurrence {
  const new({
    required this.sourceKey,
    required this.fireAtUtc,
    required this.title,
    this.body,
    this.actions = const [],
  });

  /// Stable key of the originating record, e.g. `reminder:<uuid>`.
  final String sourceKey;
  final DateTime fireAtUtc;
  final String title;
  final String? body;

  /// Buttons (Android, Windows), in display order.
  final List<ReminderAction> actions;

  int get id => notificationId(sourceKey, fireAtUtc);

  NotificationModule get module => NotificationModule.of(sourceKey);

  /// Changes whenever anything visible changes; used to detect stale
  /// scheduled notifications that keep the same id.
  String get fingerprint =>
      '$sourceKey|${fireAtUtc.toUtc().toIso8601String()}|'
      '${fnv1a32('$title\u0000${body ?? ''}')}|v$notificationLookVersion';

  @override
  bool operator ==(Object other) =>
      other is ReminderOccurrence &&
      other.sourceKey == sourceKey &&
      other.fireAtUtc == fireAtUtc &&
      other.title == title &&
      other.body == body &&
      listEquals(other.actions, actions);

  @override
  int get hashCode =>
      Object.hash(sourceKey, fireAtUtc, title, body, Object.hashAll(actions));

  @override
  String toString() => 'ReminderOccurrence($sourceKey @ $fireAtUtc)';
}

/// Provides the occurrences of one module (standalone reminders, events,
/// birthdays, routines...) inside a time range.
abstract interface class ReminderSource {
  Future<List<ReminderOccurrence>> occurrencesBetween(
    DateTime fromUtc,
    DateTime toUtc,
  );
}
