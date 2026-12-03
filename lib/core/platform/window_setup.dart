import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:flutter/widgets.dart';
import 'package:window_manager/window_manager.dart';

/// Desktop window size constraints.
///
/// The initial size/position is NOT set here: the native runner
/// (`windows/runner/main.cpp`, 1280×720 logical at origin 10,10, DPI-aware)
/// already creates the window so that its title bar is always on screen.
/// Resizing + centering from Dart pushed the caption above the top of
/// smaller/scaled screens (window taller than the work area).
abstract final class AppWindow {
  /// Kept below the 600 px breakpoint on purpose so the compact layout
  /// (bottom NavigationBar) is reachable by narrowing the window.
  static const Size minimumSize = Size(360, 560);
}

/// Configures the native window on desktop; no-op elsewhere.
///
/// Uses the window_manager 0.6 native API (not the deprecated `legacy.dart`).
// TODO(macos): verify window_manager setup when the macOS target is added.
void setUpWindow() {
  if (!AppPlatform.supportsWindowManagement) return;

  final window = WindowManager.instance.getCurrent();
  if (window == null) return;

  // The native API already works in logical (DPI-independent) pixels on
  // Windows — verified at 125 % scaling — so tokens are passed as-is.
  window.minimumSize = AppWindow.minimumSize.toNative();
}

/// Brings the window back to the front (e.g. after signing in in the
/// browser). Windows may only flash the taskbar button instead.
void bringWindowToFront() {
  if (!AppPlatform.supportsWindowManagement) return;
  final window = WindowManager.instance.getCurrent();
  if (window == null) return;
  if (window.isMinimized) window.restore();
  window
    ..show()
    ..focus();
}
