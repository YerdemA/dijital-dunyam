import 'package:dijital_dunyam/core/l10n/generated/app_localizations_en.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/notifications/notification_bootstrap.dart';
import 'package:dijital_dunyam/core/notifications/notification_look.dart';
import 'package:dijital_dunyam/core/notifications/reminder_occurrence.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the module comes from the source key', () {
    expect(NotificationModule.of('event:e1:15'), NotificationModule.event);
    expect(NotificationModule.of('birthday:p:0'), NotificationModule.birthday);
    expect(
      NotificationModule.of('routine:r:2026-12-02:480'),
      NotificationModule.routine,
    );
    expect(NotificationModule.of('task:t:0'), NotificationModule.task);
    expect(NotificationModule.of('reminder:x'), NotificationModule.reminder);
    expect(NotificationModule.of('odd'), NotificationModule.reminder);
  });

  test('modules have their own channel, icon, color and group', () {
    const all = NotificationModule.values;
    expect({for (final m in all) m.channelId}, hasLength(all.length));
    expect({for (final m in all) m.icon}, hasLength(all.length));
    expect({for (final m in all) m.color}, hasLength(all.length));
    expect({for (final m in all) m.group}, hasLength(all.length));
    // Users' settings of the original channel are kept.
    expect(NotificationModule.reminder.channelId, 'reminders');
  });

  test('every module has a named channel in both languages', () {
    for (final l10n in [AppLocalizationsTr(), AppLocalizationsEn()]) {
      final strings = notificationStringsFrom(l10n);
      for (final m in NotificationModule.values) {
        expect(strings.channel(m).name, isNotEmpty);
        expect(strings.channel(m).description, isNotEmpty);
      }
      expect({
        for (final m in NotificationModule.values) strings.channel(m).name,
      }, hasLength(NotificationModule.values.length));
    }
  });

  test('a new look reschedules: the fingerprint carries its version', () {
    final o = ReminderOccurrence(
      sourceKey: 'birthday:p:0',
      fireAtUtc: DateTime.utc(2026, 12, 2, 9),
      title: 'Doğum günü: Ayşe',
    );
    expect(o.module, NotificationModule.birthday);
    expect(o.fingerprint, endsWith('|v$notificationLookVersion'));
  });
}
