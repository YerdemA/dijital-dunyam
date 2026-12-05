import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'recents_privacy.g.dart';

/// Hides the app's content in the system's recent apps view while the app
/// lock is on (MASVS-PLATFORM: no app snapshot outside the lock).
abstract interface class RecentsPrivacy {
  Future<void> setHidden({required bool hidden});
}

/// Android 13+: `Activity.setRecentsScreenshotEnabled` (MainActivity.kt).
/// Older Android keeps the snapshot (FLAG_SECURE would also block the
/// user's own screenshots).
// TODO(ios): cover the window on applicationWillResignActive.
// TODO(macos): not needed (no app snapshots).
class ChannelRecentsPrivacy implements RecentsPrivacy {
  static const MethodChannel _channel = MethodChannel(
    'com.yerdema.dijitaldunyam/privacy',
  );

  @override
  Future<void> setHidden({required bool hidden}) async {
    try {
      await _channel.invokeMethod<void>('setRecentsHidden', hidden);
    } on Object catch (e) {
      debugPrint('Recents privacy failed: $e');
    }
  }
}

class _NoRecentsPrivacy implements RecentsPrivacy {
  const new();

  @override
  Future<void> setHidden({required bool hidden}) async {}
}

@Riverpod(keepAlive: true)
RecentsPrivacy recentsPrivacy(Ref ref) => AppPlatform.supportsRecentsPrivacy
    ? ChannelRecentsPrivacy()
    : const _NoRecentsPrivacy();
