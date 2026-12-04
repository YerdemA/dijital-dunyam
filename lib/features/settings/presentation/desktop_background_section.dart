import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/features/settings/presentation/desktop_background_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Settings (Windows): keep running in the notification area, start with
/// Windows.
class DesktopBackgroundSection extends ConsumerWidget {
  const new({super.key});

  static const ValueKey<String> keepRunningKey = ValueKey('desktop.keep');
  static const ValueKey<String> launchAtLoginKey = ValueKey('desktop.login');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final state = ref.watch(desktopBackgroundControllerProvider);
    final controller = ref.read(desktopBackgroundControllerProvider.notifier);
    return Column(
      children: [
        SwitchListTile(
          key: keepRunningKey,
          secondary: const Icon(Icons.notifications_active_outlined),
          title: Text(l10n.desktopKeepRunning),
          subtitle: Text(l10n.desktopKeepRunningHint),
          value: state.keepRunning,
          onChanged: (on) => unawaited(controller.setKeepRunning(on: on)),
        ),
        SwitchListTile(
          key: launchAtLoginKey,
          secondary: const Icon(Icons.power_settings_new),
          title: Text(l10n.desktopLaunchAtLogin),
          subtitle: Text(l10n.desktopLaunchAtLoginHint),
          value: state.launchAtLogin,
          onChanged: (on) {
            if (!controller.setLaunchAtLogin(on: on)) {
              ScaffoldMessenger.of(context)
                ..hideCurrentSnackBar()
                ..showSnackBar(
                  SnackBar(content: Text(l10n.desktopLaunchAtLoginFailed)),
                );
            }
          },
        ),
      ],
    );
  }
}
