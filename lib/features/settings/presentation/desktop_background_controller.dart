import 'package:dijital_dunyam/core/notifications/notification_bootstrap.dart';
import 'package:dijital_dunyam/core/platform/app_tray.dart';
import 'package:dijital_dunyam/features/settings/data/settings_providers.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'desktop_background_controller.g.dart';

/// Windows: staying in the notification area and starting with Windows.
typedef DesktopBackground = ({bool keepRunning, bool launchAtLogin});

@Riverpod(keepAlive: true)
class DesktopBackgroundController extends _$DesktopBackgroundController {
  @override
  DesktopBackground build() => (keepRunning: true, launchAtLogin: false);

  AppTray get _tray => ref.read(appTrayProvider);

  /// Reads the choices and shows the tray icon (`main`, desktop only).
  Future<void> start() async {
    if (!_tray.supported) return;
    var keepRunning = true;
    try {
      keepRunning = !await ref
          .read(settingsRepositoryProvider)
          .loadFlag(SettingsFlag.closeQuitsApp);
    } on Object catch (e) {
      debugPrint('Reading the tray choice failed: $e');
    }
    state = (keepRunning: keepRunning, launchAtLogin: _tray.launchAtLogin);
    final l10n = appStringsForNotifications();
    await _tray.start((
      tooltip: l10n.trayTooltip,
      open: l10n.trayOpen,
      quit: l10n.trayQuit,
    ), keepRunning: keepRunning);
  }

  Future<void> setKeepRunning({required bool on}) async {
    state = (keepRunning: on, launchAtLogin: state.launchAtLogin);
    _tray.keepRunningOnClose(on);
    await ref
        .read(settingsRepositoryProvider)
        .saveFlag(SettingsFlag.closeQuitsApp, value: !on);
  }

  /// `false` when the system refused (the switch stays as it was).
  bool setLaunchAtLogin({required bool on}) {
    if (!_tray.setLaunchAtLogin(on: on)) return false;
    state = (keepRunning: state.keepRunning, launchAtLogin: on);
    return true;
  }
}
