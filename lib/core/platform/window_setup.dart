import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:flutter/widgets.dart';
import 'package:window_manager/window_manager.dart';

/// Desktop window size constraints.
abstract final class AppWindow {
  static const Size initialSize = Size(1280, 800);

  /// Kept below the 600 px breakpoint on purpose so the compact layout
  /// (bottom NavigationBar) is reachable by narrowing the window.
  static const Size minimumSize = Size(360, 560);
}

/// Configures the native window on desktop; no-op elsewhere.
///
/// Uses the window_manager 0.6 native API (not the deprecated `legacy.dart`).
/// The window title comes from the native runner
/// (`windows/runner/main.cpp`), so no user-facing text is set here.
// TODO(macos): verify window_manager setup when the macOS target is added.
void setUpWindow() {
  if (!AppPlatform.supportsWindowManagement) return;

  final window = WindowManager.instance.getCurrent();
  if (window == null) return;

  // The native API works in physical pixels on Windows; our tokens are
  // logical pixels, so scale by the current display's pixel ratio.
  final views = WidgetsBinding.instance.platformDispatcher.views;
  final ratio = views.isEmpty ? 1.0 : views.first.devicePixelRatio;
  window
    ..minimumSize = (AppWindow.minimumSize * ratio).toNative()
    ..setSize((AppWindow.initialSize * ratio).toNative(), false)
    ..center();
}
