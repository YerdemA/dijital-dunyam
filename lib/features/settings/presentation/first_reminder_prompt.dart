import 'package:dijital_dunyam/core/notifications/notification_permission_controller.dart';
import 'package:dijital_dunyam/core/notifications/presentation/notification_permission_sheet.dart';
import 'package:dijital_dunyam/features/settings/data/settings_providers.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Call after saving something with a reminder: the first time on this
/// device (and only while notifications are not allowed) it explains why and
/// asks for the permission. Later the Settings page offers it.
Future<void> askNotificationsAfterFirstReminder(
  BuildContext context,
  WidgetRef ref,
) async {
  final settings = ref.read(settingsRepositoryProvider);
  // Keeps the (auto-disposed) permission state alive during the prompt.
  final keepAlive = ref.listenManual(
    notificationPermissionControllerProvider,
    (_, _) {},
  );
  try {
    if (await settings.loadFlag(SettingsFlag.notificationPromptShown)) return;
    final current = await ref.read(
      notificationPermissionControllerProvider.future,
    );
    if (current.notificationsGranted) return;
    await settings.saveFlag(SettingsFlag.notificationPromptShown);
    if (!context.mounted) return;
    await ensureNotificationPermission(context, ref);
  } on Object catch (e) {
    // Saving already happened; a failed prompt must not block closing.
    debugPrint('Notification prompt failed: $e');
  } finally {
    keepAlive.close();
  }
}
