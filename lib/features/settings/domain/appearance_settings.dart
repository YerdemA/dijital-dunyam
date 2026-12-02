import 'package:dijital_dunyam/core/theme/app_theme_style.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'appearance_settings.freezed.dart';

/// Light/dark preference. Stored by name — never rename values without a
/// migration of the stored string.
enum AppThemeMode {
  system,
  light,
  dark;

  static AppThemeMode parse(String? value, {required AppThemeMode fallback}) =>
      values.firstWhere((m) => m.name == value, orElse: () => fallback);
}

/// The user's look-and-feel choice. Device-local (not synced).
@freezed
abstract class AppearanceSettings with _$AppearanceSettings {
  const factory({
    @Default(AppThemeStyle.fallback) AppThemeStyle style,
    @Default(AppThemeMode.system) AppThemeMode mode,
  }) = _AppearanceSettings;

  static const AppearanceSettings defaults = AppearanceSettings();

  /// Mode a style starts in when it is picked: luxe is designed dark-first.
  static AppThemeMode preferredModeFor(AppThemeStyle style) =>
      style == AppThemeStyle.luxe ? AppThemeMode.dark : AppThemeMode.system;
}
