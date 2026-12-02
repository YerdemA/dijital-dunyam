import 'package:dijital_dunyam/core/theme/app_theme_style.dart';
import 'package:dijital_dunyam/features/settings/data/settings_providers.dart';
import 'package:dijital_dunyam/features/settings/domain/appearance_settings.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'appearance_controller.g.dart';

/// Current appearance. Starts at defaults; `main` awaits [load] before the
/// first frame so the stored theme is used without a flash.
@Riverpod(keepAlive: true)
class AppearanceController extends _$AppearanceController {
  @override
  AppearanceSettings build() => AppearanceSettings.defaults;

  /// Reads the stored preference. Failures keep the defaults (the app must
  /// still start if the settings table cannot be read).
  Future<void> load() async {
    try {
      state = await ref.read(settingsRepositoryProvider).loadAppearance();
    } on Object catch (e) {
      debugPrint('Loading appearance failed: $e');
    }
  }

  /// Switches the style; the mode jumps to the style's preferred one (luxe is
  /// dark-first) and can be changed afterwards.
  Future<void> setStyle(AppThemeStyle style) => _update(
    state.copyWith(
      style: style,
      mode: AppearanceSettings.preferredModeFor(style),
    ),
  );

  Future<void> setMode(AppThemeMode mode) =>
      _update(state.copyWith(mode: mode));

  Future<void> _update(AppearanceSettings next) async {
    if (next == state) return;
    state = next;
    try {
      await ref.read(settingsRepositoryProvider).saveAppearance(next);
    } on Object catch (e) {
      // The new look stays for this session even if saving fails.
      debugPrint('Saving appearance failed: $e');
    }
  }
}
