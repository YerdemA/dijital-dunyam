import 'package:dijital_dunyam/core/notifications/notification_id.dart';
import 'package:flutter/foundation.dart';

/// One concrete moment a notification should fire, produced by a
/// [ReminderSource].
@immutable
class ReminderOccurrence {
  const new({
    required this.sourceKey,
    required this.fireAtUtc,
    required this.title,
    this.body,
  });

  /// Stable key of the originating record, e.g. `reminder:<uuid>`.
  final String sourceKey;
  final DateTime fireAtUtc;
  final String title;
  final String? body;

  int get id => notificationId(sourceKey, fireAtUtc);

  /// Changes whenever anything visible changes; used to detect stale
  /// scheduled notifications that keep the same id.
  String get fingerprint =>
      '$sourceKey|${fireAtUtc.toUtc().toIso8601String()}|'
      '${fnv1a32('$title\u0000${body ?? ''}')}';

  @override
  bool operator ==(Object other) =>
      other is ReminderOccurrence &&
      other.sourceKey == sourceKey &&
      other.fireAtUtc == fireAtUtc &&
      other.title == title &&
      other.body == body;

  @override
  int get hashCode => Object.hash(sourceKey, fireAtUtc, title, body);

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
