import 'package:dijital_dunyam/core/theme/app_theme_style.dart';
import 'package:material_ui/material_ui.dart';

/// Typography tokens.
///
/// Fonts are bundled (assets/fonts, SIL OFL 1.1) so the app works offline.
/// They are variable fonts; `fontWeight` drives their `wght` axis (measured
/// on the test engine, the Android emulator and Windows, 2026-12-02), so no
/// explicit `fontVariations` are needed.
abstract final class AppTypography {
  static const String inter = 'Inter';
  static const String nunito = 'Nunito';
  static const String manrope = 'Manrope';

  /// Code in notes: the platform's monospace font (not bundled).
  static const String mono = 'monospace';
  static const List<String> monoFallback = [
    'Consolas',
    'Menlo',
    'Roboto Mono',
    'Courier New',
  ];

  /// Letter spacing of luxe labels and buttons: a refined, tracked look.
  static const double luxeTracking = 0.6;

  /// Font family of a style.
  static String fontFamilyOf(AppThemeStyle style) => switch (style) {
    AppThemeStyle.calm => inter,
    AppThemeStyle.warm => nunito,
    AppThemeStyle.luxe => manrope,
  };

  /// Applies the style's family and app-wide tweaks on top of the Material 3
  /// type scale.
  static TextTheme apply(TextTheme base, AppThemeStyle style) {
    final themed = base.apply(fontFamily: fontFamilyOf(style));
    final display = style == AppThemeStyle.luxe
        // Luxe: lighter, slightly tracked-out large headings.
        ? const TextStyle(fontWeight: FontWeight.w300, letterSpacing: 0.2)
        : const TextStyle(fontWeight: FontWeight.w600);
    // Titles: warm is rounder and bolder, luxe light and airy.
    final titleWeight = switch (style) {
      AppThemeStyle.calm => FontWeight.w600,
      AppThemeStyle.warm => FontWeight.w700,
      AppThemeStyle.luxe => FontWeight.w500,
    };
    final labelTracking = style == AppThemeStyle.luxe ? luxeTracking : null;
    return themed.copyWith(
      headlineLarge: themed.headlineLarge?.merge(display),
      headlineMedium: themed.headlineMedium?.merge(display),
      headlineSmall: themed.headlineSmall?.merge(display),
      titleLarge: themed.titleLarge?.copyWith(fontWeight: titleWeight),
      titleMedium: themed.titleMedium?.copyWith(fontWeight: titleWeight),
      labelLarge: themed.labelLarge?.copyWith(letterSpacing: labelTracking),
      labelMedium: themed.labelMedium?.copyWith(letterSpacing: labelTracking),
    );
  }
}
