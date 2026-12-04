import 'package:freezed_annotation/freezed_annotation.dart';

part 'reminder.freezed.dart';

/// What a reminder belongs to. Stored by name — never rename values without
/// a migration.
enum ReminderSourceType {
  /// Not attached to another record; fires at [Reminder.fireAt].
  standalone,
  event,
  birthday,
  routine,
  task,
}

/// A reminder: either standalone (absolute [fireAt]) or attached to a source
/// record that defines the occurrence times ([minutesBefore] each occurrence).
@freezed
abstract class Reminder with _$Reminder {
  const factory({
    required String id,
    required ReminderSourceType sourceType,
    required DateTime createdAt,
    required DateTime updatedAt,
    String? sourceId,
    @Default(0) int minutesBefore,

    /// UTC. Only for [ReminderSourceType.standalone].
    DateTime? fireAt,
    String? title,
    String? body,
  }) = _Reminder;
}
