import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/notifications/notification_permission_controller.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Makes sure notifications are allowed before the first reminder is saved.
///
/// Explains *why* first (sheet), then shows the system prompt. Returns `true`
/// when notifications are allowed. Never blocks saving the data itself.
Future<bool> ensureNotificationPermission(
  BuildContext context,
  WidgetRef ref,
) async {
  final provider = notificationPermissionControllerProvider;
  final current = await ref.read(provider.future);
  if (current.notificationsGranted) return true;
  if (!context.mounted) return false;

  final messenger = ScaffoldMessenger.of(context);
  final deniedText = context.l10n.permissionDenied;
  final allow = await showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    builder: (_) => const NotificationPermissionSheet(),
  );
  if (allow != true) return false;

  final granted = await ref.read(provider.notifier).requestNotifications();
  if (!granted) {
    messenger.showSnackBar(SnackBar(content: Text(deniedText)));
  }
  return granted;
}

class NotificationPermissionSheet extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        0,
        AppSpacing.xl,
        AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Icon(
            Icons.notifications_active_outlined,
            size: AppSizes.iconLg,
            color: context.colorScheme.primary,
          ),
          const SizedBox(height: AppSpacing.lg),
          Text(
            l10n.permissionSheetTitle,
            textAlign: TextAlign.center,
            style: context.textTheme.titleLarge,
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            l10n.permissionSheetBody,
            textAlign: TextAlign.center,
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: AppSpacing.xl),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.grantPermission),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.permissionSheetLater),
          ),
        ],
      ),
    );
  }
}
