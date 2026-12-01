import 'package:dijital_dunyam/core/platform/app_platform.dart';

/// Sliding-window limits (CLAUDE.md "Bildirimler").
abstract final class NotificationLimits {
  /// Only occurrences within this window are scheduled.
  static const Duration window = Duration(days: 14);

  /// iOS keeps at most ~64 pending local notifications.
  static const int iosMaxPending = 64;

  /// Android caps alarms per app at 500; keep headroom.
  static const int defaultMaxPending = 400;

  // TODO(ios): verify the 64 limit on device when the iOS target is added.
  static int get maxPending => AppPlatform.isIOS || AppPlatform.isMacOS
      ? iosMaxPending
      : defaultMaxPending;
}
