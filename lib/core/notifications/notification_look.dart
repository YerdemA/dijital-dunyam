import 'package:dijital_dunyam/core/theme/app_palette.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// The module a notification comes from; decides its channel, icon, color
/// and group (Faz 12.9).
enum NotificationModule {
  reminder('reminders', 'ic_stat_reminder'),
  event('events', 'ic_stat_event'),
  birthday('birthdays', 'ic_stat_birthday'),
  routine('routines', 'ic_stat_routine'),
  task('tasks', 'ic_stat_task');

  new(this.channelId, this.icon);

  /// Android channel id. `reminders` is the original single channel, so
  /// users' settings for it are kept.
  final String channelId;

  /// Monochrome small icon (`android/app/src/main/res/drawable`).
  final String icon;

  /// Group of notifications from this module (Android `groupKey`, Windows
  /// header id).
  String get group => 'sebbo.$name';

  /// From a `ReminderOccurrence.sourceKey` (`event:<id>:<minutes>`...).
  static NotificationModule of(String sourceKey) =>
      switch (sourceKey.split(':').first) {
        'event' => event,
        'birthday' => birthday,
        'routine' => routine,
        'task' => task,
        _ => reminder,
      };

  /// Accent of the module (the calm light palette reads well on both the
  /// light and the dark notification shade).
  Color get color => switch (this) {
    reminder => AppPalette.calm.seed,
    event => AppPalette.calm.light.calendar,
    birthday => AppPalette.calm.light.birthdays,
    routine => AppPalette.calm.light.routines,
    task => AppPalette.calm.light.tasks,
  };
}

/// Name and description of an Android channel.
@immutable
class NotificationChannelText {
  const new(this.name, this.description);

  final String name;
  final String description;
}

/// Bumped when the look of notifications changes, so already scheduled ones
/// are scheduled again with the new look (see `ReminderOccurrence`).
const int notificationLookVersion = 2;
