import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/notifications/notification_permission_controller.dart';
import 'package:dijital_dunyam/core/notifications/presentation/notification_permission_sheet.dart';
import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:dijital_dunyam/core/platform/app_tray.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/app_lock/presentation/app_lock_section.dart';
import 'package:dijital_dunyam/features/auth/data/auth_providers.dart';
import 'package:dijital_dunyam/features/auth/presentation/account_section.dart';
import 'package:dijital_dunyam/features/backup/presentation/backup_section.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_transfer_tiles.dart';
import 'package:dijital_dunyam/features/calendar/presentation/device_calendar_providers.dart';
import 'package:dijital_dunyam/features/calendar/presentation/device_calendar_widgets.dart';
import 'package:dijital_dunyam/features/calendar/presentation/holidays_page.dart';
import 'package:dijital_dunyam/features/settings/presentation/appearance_section.dart';
import 'package:dijital_dunyam/features/settings/presentation/desktop_background_section.dart';
import 'package:dijital_dunyam/features/settings/presentation/feedback_tiles.dart';
import 'package:dijital_dunyam/features/settings/presentation/language_tile.dart';
import 'package:dijital_dunyam/features/update/presentation/update_widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

class SettingsPage extends ConsumerWidget {
  const new({super.key});

  static const ValueKey<String> privacyKey = ValueKey('settings.privacy');
  static const ValueKey<String> whatsNewKey = ValueKey('settings.whatsNew');

  static const ValueKey<String> testButtonKey = ValueKey(
    'testNotificationButton',
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final hasAccounts = ref.watch(authRepositoryProvider) != null;
    return Scaffold(
      appBar: AppBar(title: Text(l10n.settingsTitle)),
      body: Scrollbar(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
          children: [
            if (hasAccounts) ...[
              _SectionHeader(l10n.accountSectionTitle),
              const AccountSection(),
            ],
            _SectionHeader(l10n.appearanceSectionTitle),
            const AppearanceSection(),
            const LanguageTile(),
            _SectionHeader(l10n.appLockSectionTitle),
            const AppLockSection(),
            _SectionHeader(l10n.calendarSectionTitle),
            const HolidaySwitches(),
            if (ref.watch(deviceCalendarSourceProvider).isAvailable) ...[
              const DeviceCalendarSwitch(),
              const PhoneCalendarsTile(),
            ],
            const CalendarTransferTiles(),
            if (ref.watch(appTrayProvider).supported) ...[
              _SectionHeader(l10n.desktopSectionTitle),
              const DesktopBackgroundSection(),
            ],
            _SectionHeader(l10n.notificationsSectionTitle),
            const _NotificationSettings(),
            _SectionHeader(l10n.backupSectionTitle),
            const BackupSection(),
            _SectionHeader(l10n.aboutSectionTitle),
            ListTile(
              key: privacyKey,
              leading: const Icon(Icons.privacy_tip_outlined),
              title: Text(l10n.privacyPolicy),
              subtitle: Text(l10n.privacyPolicySubtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(AppRoutes.privacy),
            ),
            ListTile(
              key: whatsNewKey,
              leading: const Icon(Icons.auto_awesome_outlined),
              title: Text(l10n.whatsNewTitle),
              subtitle: Text(l10n.whatsNewSubtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => context.push(AppRoutes.whatsNew),
            ),
            const FeedbackTiles(),
            const AppVersionTile(),
          ],
        ),
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const new(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Text(
        text,
        style: context.textTheme.titleSmall?.copyWith(
          color: context.colorScheme.primary,
        ),
      ),
    );
  }
}

class _NotificationSettings extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final permission = ref.watch(notificationPermissionControllerProvider);
    final controller = ref.read(
      notificationPermissionControllerProvider.notifier,
    );
    final state = permission.value;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: const Icon(Icons.notifications_outlined),
          title: Text(l10n.notificationsTileTitle),
          subtitle: state == null
              ? null
              : Text(
                  state.notificationsGranted
                      ? l10n.notificationsGranted
                      : l10n.notificationsDenied,
                ),
          trailing: state == null || state.notificationsGranted
              ? null
              : TextButton(
                  onPressed: () => ensureNotificationPermission(context, ref),
                  child: Text(l10n.grantPermission),
                ),
        ),
        if (state?.exactAlarms != null)
          ListTile(
            leading: const Icon(Icons.alarm_outlined),
            title: Text(l10n.exactAlarmTitle),
            subtitle: Text(
              state!.exactAlarms!
                  ? l10n.exactAlarmGranted
                  : l10n.exactAlarmDenied,
            ),
            trailing: state.exactAlarms!
                ? null
                : TextButton(
                    onPressed: controller.requestExactAlarms,
                    child: Text(l10n.grantPermission),
                  ),
          ),
        if (AppPlatform.isWindows)
          ListTile(
            leading: const Icon(Icons.info_outline),
            subtitle: Text(l10n.windowsNotificationInfo),
          ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.tonalIcon(
              key: SettingsPage.testButtonKey,
              onPressed: () => _sendTestNotification(context, ref),
              icon: const Icon(Icons.send_outlined),
              label: Text(l10n.testNotificationAction),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _sendTestNotification(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    await ensureNotificationPermission(context, ref);
    await ref
        .read(reminderRepositoryProvider)
        .create(
          sourceType: ReminderSourceType.standalone,
          fireAt: nowUtc().add(const Duration(minutes: 1)),
          title: l10n.testNotificationTitle,
          body: l10n.testNotificationBody,
        );
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.testNotificationScheduled)),
    );
  }
}
