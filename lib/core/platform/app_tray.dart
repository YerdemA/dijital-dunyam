import 'dart:convert';

import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:nativeapi/nativeapi.dart' as native;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:window_manager/window_manager.dart';

part 'app_tray.g.dart';

/// Texts of the notification-area icon.
typedef AppTrayStrings = ({String tooltip, String open, String quit});

/// The desktop app in the background: an icon in the notification area,
/// staying there when the window is closed (so reminders keep being
/// planned) and starting with Windows.
abstract interface class AppTray {
  /// Whether this platform has it (the settings show it only then).
  bool get supported;

  /// Shows the icon and starts catching the window's close button.
  Future<void> start(AppTrayStrings strings, {required bool keepRunning});

  /// Closing the window hides it (`true`) or quits the app.
  void keepRunningOnClose(bool value);

  /// Whether the app starts with Windows (read from the system).
  bool get launchAtLogin;

  /// Turns starting with Windows on or off; `false` when it failed.
  bool setLaunchAtLogin({required bool on});
}

/// No notification area (phones, tests).
class NoAppTray implements AppTray {
  const new();

  @override
  bool get supported => false;

  @override
  Future<void> start(
    AppTrayStrings strings, {
    required bool keepRunning,
  }) async {}

  @override
  void keepRunningOnClose(bool value) {}

  @override
  bool get launchAtLogin => false;

  @override
  bool setLaunchAtLogin({required bool on}) => false;
}

/// [AppTray] with nativeapi (the layer under window_manager).
class NativeAppTray implements AppTray {
  /// Registry value / login item name. The installer's "start with
  /// Windows" task writes the same one (`windows/installer/sebbo.iss`).
  static const String loginId = 'Sebbo';

  /// Argument the login entry passes: the runner keeps the window hidden.
  static const String minimizedArgument = '--minimized';

  static const String _icon = 'assets/icon/tray.png';

  bool _keepRunning = true;
  String _displayName = loginId;
  bool _quitting = false;
  native.TrayIcon? _tray;
  // Kept alive: the native side drops listeners of collected objects.
  final List<Object> _keep = [];

  @override
  bool get supported => true;

  Window? get _window => WindowManager.instance.getCurrent();

  @override
  Future<void> start(
    AppTrayStrings strings, {
    required bool keepRunning,
  }) async {
    _keepRunning = keepRunning;
    _displayName = strings.tooltip;
    try {
      final bytes = await rootBundle.load(_icon);
      final tray = native.TrayIcon.create();
      if (tray == null) return;
      _tray = tray;
      tray
        ..icon = native.Image.fromBase64(
          base64Encode(bytes.buffer.asUint8List()),
        )
        ..setTooltip(strings.tooltip);
      final menu = native.Menu.create();
      final open = native.MenuItem.createWithLabelAndType(
        strings.open,
        native.MenuItemType.normal,
      );
      final quit = native.MenuItem.createWithLabelAndType(
        strings.quit,
        native.MenuItemType.normal,
      );
      if (menu != null && open != null && quit != null) {
        open.addListener((e) {
          if (e is native.MenuItemClickedEvent) _show();
        });
        quit.addListener((e) {
          if (e is native.MenuItemClickedEvent) _quit();
        });
        menu
          ..addItem(open)
          ..addSeparator()
          ..addItem(quit);
        tray
          ..setContextMenu(menu)
          ..setContextMenuTrigger(native.ContextMenuTrigger.rightClicked);
        _keep.addAll([menu, open, quit]);
      }
      tray
        ..addListener((e) {
          if (e is native.TrayIconClickedEvent ||
              e is native.TrayIconDoubleClickedEvent) {
            _show();
          }
        })
        ..setVisible(true);
      _window?.addListener((e) {
        if (e is WindowCloseRequestedEvent && _keepRunning && !_quitting) {
          e.request.cancel();
          _window?.hide();
        }
      });
    } on Object catch (e) {
      debugPrint('Tray icon failed: $e');
    }
  }

  void _show() {
    final window = _window;
    if (window == null) return;
    if (window.isMinimized) window.restore();
    window
      ..show()
      ..focus();
  }

  void _quit() {
    _quitting = true;
    _tray?.setVisible(false);
    _window?.close();
  }

  @override
  void keepRunningOnClose(bool value) => _keepRunning = value;

  native.LaunchAtLogin? _login() =>
      native.LaunchAtLogin.createWithIdAndDisplayName(loginId, _displayName);

  @override
  bool get launchAtLogin {
    try {
      return _login()?.isEnabled ?? false;
    } on Object catch (e) {
      debugPrint('Reading launch at login failed: $e');
      return false;
    }
  }

  @override
  bool setLaunchAtLogin({required bool on}) {
    try {
      final login = _login();
      if (login == null) return false;
      if (!on) return login.disable();
      final program = login.executablePath;
      if (program == null ||
          !login.setProgram(program, const [minimizedArgument])) {
        return false;
      }
      return login.enable();
    } on Object catch (e) {
      debugPrint('Changing launch at login failed: $e');
      return false;
    }
  }
}

@Riverpod(keepAlive: true)
AppTray appTray(Ref ref) =>
    AppPlatform.supportsTray ? NativeAppTray() : const NoAppTray();
