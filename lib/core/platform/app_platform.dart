import 'package:flutter/foundation.dart';

/// Single source of truth for platform capabilities.
///
/// Shared code must NOT use `dart:io` `Platform` checks; ask this class
/// instead. It relies on [defaultTargetPlatform] and [kIsWeb], so it compiles
/// on every target (including web) and can be overridden in tests via
/// `debugDefaultTargetPlatformOverride`.
abstract final class AppPlatform {
  static bool get isWeb => kIsWeb;

  static bool get isAndroid => _is(TargetPlatform.android);
  static bool get isIOS => _is(TargetPlatform.iOS);
  static bool get isWindows => _is(TargetPlatform.windows);
  static bool get isMacOS => _is(TargetPlatform.macOS);
  static bool get isLinux => _is(TargetPlatform.linux);

  static bool get isMobile => isAndroid || isIOS;
  static bool get isDesktop => isWindows || isMacOS || isLinux;

  /// Product name of the platform, for support mails (not translated).
  static String get name => switch (defaultTargetPlatform) {
    _ when kIsWeb => 'Web',
    TargetPlatform.android => 'Android',
    TargetPlatform.iOS => 'iOS',
    TargetPlatform.windows => 'Windows',
    TargetPlatform.macOS => 'macOS',
    TargetPlatform.linux => 'Linux',
    TargetPlatform.fuchsia => 'Fuchsia',
  };

  /// Native window control (min size, title...) via window_manager.
  static bool get supportsWindowManagement => isDesktop;

  /// Notification-area icon, keep running when closed, launch at login.
  // TODO(macos): nativeapi supports the menu bar and login items too.
  static bool get supportsTray => isWindows;

  /// Periodic background work via workmanager (Android/iOS only). On desktop,
  /// notifications are rescheduled on app start and on data changes.
  static bool get supportsBackgroundTasks => isMobile;

  /// Reading the phone's own calendar (device_calendar_plus).
  // TODO(ios): the plugin supports iOS (EventKit); enable with the
  // NSCalendarsFullAccessUsageDescription text in Info.plist.
  static bool get supportsDeviceCalendar => isAndroid;

  /// Haptic feedback is meaningful only on phones.
  // TODO(ios): flutter_contacts supports iOS; enable with the
  // NSContactsUsageDescription text in Info.plist.
  /// Birthdays can be imported from the phone's address book.
  static bool get supportsPhoneContacts => isAndroid;

  static bool get supportsHaptics => isMobile;

  /// The app lock can hide the app's snapshot in the recent apps view.
  // TODO(ios): a cover view while inactive would do the same.
  static bool get supportsRecentsPrivacy => isAndroid;

  /// Home screen widgets (home_widget; Today summary and routines).
  // TODO(ios): the plugin supports WidgetKit; needs a widget extension.
  static bool get supportsHomeWidgets => isAndroid;

  /// Google sign-in with the system account picker.
  // TODO(ios): google_sign_in supports iOS; needs an iOS client id and Sign
  // in with Apple next to it (App Store rule).
  static bool get supportsNativeGoogleSignIn => isAndroid;

  /// Browser sign-in that returns to the app through a local address
  /// (desktop: no system account picker).
  // TODO(macos): works the same; needs the network.server entitlement.
  static bool get supportsBrowserSignIn => isWindows || isLinux;

  /// The app looks for new versions itself: Windows builds come from GitHub
  /// Releases (CLAUDE.md), phones update through their stores.
  // TODO(macos): same once there is a macOS download outside the App Store;
  // a Microsoft Store (MSIX) build must turn this off.
  static bool get supportsUpdateCheck => isWindows;

  static bool _is(TargetPlatform platform) =>
      !kIsWeb && defaultTargetPlatform == platform;
}
