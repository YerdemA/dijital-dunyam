import 'package:dijital_dunyam/core/theme/app_colors.dart';
import 'package:dijital_dunyam/core/theme/app_palette.dart';
import 'package:dijital_dunyam/core/theme/app_shapes.dart';
import 'package:dijital_dunyam/core/theme/app_theme_style.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/app_typography.dart';
import 'package:material_ui/material_ui.dart';

/// Builds [ThemeData] for a visual style and brightness from tokens.
abstract final class AppTheme {
  static StylePalette paletteOf(AppThemeStyle style) => switch (style) {
    AppThemeStyle.calm => AppPalette.calm,
    AppThemeStyle.warm => AppPalette.warm,
    AppThemeStyle.luxe => AppPalette.luxe,
  };

  static final Map<(AppThemeStyle, Brightness), ThemeData> _cache = {};

  /// Themes are immutable, so each combination is built once.
  static ThemeData of(AppThemeStyle style, Brightness brightness) =>
      _cache[(style, brightness)] ??= _build(style, brightness);

  /// Selected segments, chips and the navigation indicator put
  /// `onSecondaryContainer` on `secondaryContainer`; at least this contrast.
  static const double minSelectedContrast = 7;

  /// WCAG contrast ratio of two colors (1–21).
  static double contrast(Color a, Color b) {
    final la = a.computeLuminance();
    final lb = b.computeLuminance();
    return la > lb ? (la + 0.05) / (lb + 0.05) : (lb + 0.05) / (la + 0.05);
  }

  /// The fidelity scheme (luxe) gives a low-contrast `onSecondaryContainer`
  /// (≈ 4.5:1); then the plain text color is used instead.
  static ColorScheme readable(ColorScheme scheme) =>
      contrast(scheme.secondaryContainer, scheme.onSecondaryContainer) >=
          minSelectedContrast
      ? scheme
      : scheme.copyWith(onSecondaryContainer: scheme.onSurface);

  static ThemeData _build(AppThemeStyle style, Brightness brightness) {
    final palette = paletteOf(style);
    final appColors = AppColors.from(palette, brightness);
    final shapes = AppShapes.of(style);
    final scheme = readable(
      ColorScheme.fromSeed(
        seedColor: palette.seed,
        brightness: brightness,
        dynamicSchemeVariant: palette.schemeVariant,
      ),
    );
    final base = ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      brightness: brightness,
      fontFamily: AppTypography.fontFamilyOf(style),
    );

    return base.copyWith(
      scaffoldBackgroundColor: appColors.background,
      canvasColor: appColors.background,
      textTheme: AppTypography.apply(base.textTheme, style),
      extensions: <ThemeExtension<dynamic>>[appColors, shapes],
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      appBarTheme: AppBarTheme(
        backgroundColor: appColors.background,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: scheme.surfaceContainer,
        indicatorColor: scheme.secondaryContainer,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: appColors.background,
        indicatorColor: scheme.secondaryContainer,
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primaryContainer,
        foregroundColor: scheme.onPrimaryContainer,
        shape: RoundedRectangleBorder(borderRadius: shapes.lgAll),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        showDragHandle: true,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(shapes.lg)),
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: shapes.mdAll),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(borderRadius: shapes.lgAll),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(borderRadius: shapes.mdAll),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: shapes.smAll),
      ),
      scrollbarTheme: const ScrollbarThemeData(
        radius: Radius.circular(AppRadius.full),
      ),
    );
  }
}
