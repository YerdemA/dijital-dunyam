import 'dart:async';

import 'package:dijital_dunyam/app.dart';
import 'package:dijital_dunyam/core/cloud/cloud_providers.dart';
import 'package:dijital_dunyam/core/notifications/background/background_refresh.dart';
import 'package:dijital_dunyam/core/platform/window_setup.dart';
import 'package:dijital_dunyam/core/theme/font_licenses.dart';
import 'package:dijital_dunyam/core/utils/release_logs.dart';
import 'package:dijital_dunyam/core/utils/time_zones.dart';
import 'package:dijital_dunyam/features/app_lock/presentation/app_lock_controller.dart';
import 'package:dijital_dunyam/features/auth/data/auth_providers.dart';
import 'package:dijital_dunyam/features/home_widgets/data/home_widget_background.dart';
import 'package:dijital_dunyam/features/lists/data/lists_providers.dart';
import 'package:dijital_dunyam/features/onboarding/presentation/onboarding_controller.dart';
import 'package:dijital_dunyam/features/settings/presentation/appearance_controller.dart';
import 'package:dijital_dunyam/features/settings/presentation/desktop_background_controller.dart';
import 'package:dijital_dunyam/features/settings/presentation/language_controller.dart';
import 'package:dijital_dunyam/features/sync/data/sync_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> main() async {
  silenceReleaseLogs();
  WidgetsFlutterBinding.ensureInitialized();
  setUpWindow();
  registerFontLicenses();

  final container = ProviderContainer();
  // The stored theme is applied before the first frame (no light/dark flash).
  await container.read(appearanceControllerProvider.notifier).load();
  // Language before the first frame (and for texts made outside widgets).
  await container.read(languageControllerProvider.notifier).load();
  // A locked app shows nothing before the lock screen.
  await container.read(appLockControllerProvider.notifier).load();
  // Android: no app snapshot in recent apps while the lock is on.
  container.read(appLockRecentsGuardProvider);
  // First launch opens on the introduction (decided before the first frame).
  await container.read(onboardingControllerProvider.notifier).load();
  // Cover images are shown synchronously, so their folder is resolved now.
  await container.read(coverStoreProvider).init();
  // Calendar wall times need the zone database and the device zone.
  await TimeZones.init();
  // Optional account (Faz 6): local session only, no network wait.
  await initCloud();
  container
    // Signed-in account owns this device's data (guest rows join at sign in).
    ..read(accountDataClaimerProvider)
    // Sync with the account while the app is open (no-op without one).
    ..read(syncControllerProvider);

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const DijitalDunyamApp(),
    ),
  );

  // Windows: notification-area icon; closing the window keeps the app
  // (and its reminder planning) running unless turned off.
  unawaited(
    container.read(desktopBackgroundControllerProvider.notifier).start(),
  );
  // Android: routine rows on the home screen widget are marked in the
  // background.
  unawaited(registerHomeWidgetTaps());
  // Android: daily refresh of the notification window. Not awaited so the
  // first frame is not delayed.
  unawaited(
    registerBackgroundRefresh().catchError(
      (Object e) => debugPrint('Background refresh registration failed: $e'),
    ),
  );
}
