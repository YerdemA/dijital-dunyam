import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/features/settings/data/settings_providers.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'onboarding_controller.g.dart';

/// Whether the first-launch introduction is behind us. `main` awaits [load]
/// before the first frame; the router sends to the introduction while this
/// is `false`.
@Riverpod(keepAlive: true)
class OnboardingController extends _$OnboardingController {
  /// `true` until [load]: an unreadable settings table must not lock the
  /// user out of the app.
  @override
  bool build() => true;

  /// Reads the stored flag. An install that already has data (from before
  /// the introduction existed) is marked done without showing it.
  Future<void> load() async {
    try {
      final settings = ref.read(settingsRepositoryProvider);
      var done = await settings.loadFlag(SettingsFlag.onboardingDone);
      if (!done && await ref.read(appDatabaseProvider).hasUserData()) {
        done = true;
        await settings.saveFlag(SettingsFlag.onboardingDone);
      }
      state = done;
    } on Object catch (e) {
      debugPrint('Loading onboarding state failed: $e');
    }
  }

  /// Finished or skipped: never shown again on this device.
  Future<void> finish() async {
    state = true;
    try {
      await ref
          .read(settingsRepositoryProvider)
          .saveFlag(SettingsFlag.onboardingDone);
    } on Object catch (e) {
      debugPrint('Saving onboarding state failed: $e');
    }
  }
}
