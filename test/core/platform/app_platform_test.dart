import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => debugDefaultTargetPlatformOverride = null);

  test('Android: mobile, background tasks, no window management', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(AppPlatform.isAndroid, isTrue);
    expect(AppPlatform.isMobile, isTrue);
    expect(AppPlatform.isDesktop, isFalse);
    expect(AppPlatform.supportsBackgroundTasks, isTrue);
    expect(AppPlatform.supportsWindowManagement, isFalse);
  });

  test('Windows: desktop, window management, no background tasks', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(AppPlatform.isWindows, isTrue);
    expect(AppPlatform.isDesktop, isTrue);
    expect(AppPlatform.isMobile, isFalse);
    expect(AppPlatform.supportsBackgroundTasks, isFalse);
    expect(AppPlatform.supportsWindowManagement, isTrue);
  });

  test('iOS and macOS map to mobile / desktop', () {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(AppPlatform.isMobile, isTrue);
    expect(AppPlatform.supportsBackgroundTasks, isTrue);

    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    expect(AppPlatform.isDesktop, isTrue);
  });
}
