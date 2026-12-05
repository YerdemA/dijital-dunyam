import 'package:dijital_dunyam/core/theme/app_colors.dart';
import 'package:dijital_dunyam/core/theme/app_palette.dart';
import 'package:dijital_dunyam/core/theme/app_shapes.dart';
import 'package:dijital_dunyam/core/theme/app_surfaces.dart';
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
    final surfaces = AppSurfaces.of(style);
    final isDark = brightness == Brightness.dark;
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

    // Buttons, chips and the navigation indicator: warm is pill-shaped,
    // luxe crisp, calm in between.
    final control = switch (style) {
      AppThemeStyle.warm => const StadiumBorder(),
      AppThemeStyle.calm => RoundedRectangleBorder(borderRadius: shapes.mdAll),
      AppThemeStyle.luxe => RoundedRectangleBorder(borderRadius: shapes.smAll),
    };
    // Text comes from labelLarge (tracked out in luxe).
    final buttonStyle = ButtonStyle(shape: WidgetStatePropertyAll(control));
    final card = switch (surfaces.card) {
      CardSurface.outlined => CardThemeData(
        elevation: 0,
        color: isDark
            ? scheme.surfaceContainerLow
            : scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: shapes.mdAll,
          side: BorderSide(color: scheme.outlineVariant),
        ),
      ),
      CardSurface.raised => CardThemeData(
        elevation: surfaces.cardElevation,
        color: isDark ? scheme.surfaceContainer : scheme.surfaceContainerLowest,
        shadowColor: scheme.shadow.withValues(alpha: isDark ? 0.6 : 0.25),
        shape: RoundedRectangleBorder(borderRadius: shapes.mdAll),
      ),
      CardSurface.framed => CardThemeData(
        elevation: 0,
        color: isDark
            ? scheme.surfaceContainerLow
            : scheme.surfaceContainerLowest,
        shape: RoundedRectangleBorder(
          borderRadius: shapes.mdAll,
          side: BorderSide(
            color: scheme.primary.withValues(alpha: surfaces.frameAlpha),
          ),
        ),
      ),
    };
    final transition = switch (style) {
      AppThemeStyle.calm => const FadeForwardsPageTransitionsBuilder(),
      AppThemeStyle.warm => const ZoomPageTransitionsBuilder(),
      AppThemeStyle.luxe => const FadeUpwardsPageTransitionsBuilder(),
    };

    return base.copyWith(
      scaffoldBackgroundColor: appColors.background,
      canvasColor: appColors.background,
      textTheme: AppTypography.apply(base.textTheme, style),
      extensions: <ThemeExtension<dynamic>>[appColors, shapes, surfaces],
      pageTransitionsTheme: PageTransitionsTheme(
        builders: {
          // Apple platforms keep their native swipe-back transition.
          ...const PageTransitionsTheme().builders,
          TargetPlatform.android: transition,
          TargetPlatform.windows: transition,
          TargetPlatform.linux: transition,
        },
      ),
      filledButtonTheme: FilledButtonThemeData(style: buttonStyle),
      outlinedButtonTheme: OutlinedButtonThemeData(style: buttonStyle),
      textButtonTheme: TextButtonThemeData(style: buttonStyle),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(shape: WidgetStatePropertyAll(control)),
      ),
      chipTheme: ChipThemeData(shape: control),
      dividerTheme: DividerThemeData(
        color: style == AppThemeStyle.luxe
            ? scheme.primary.withValues(alpha: surfaces.frameAlpha)
            : scheme.outlineVariant,
        thickness: AppSizes.hairline,
      ),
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
        indicatorShape: control,
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: appColors.background,
        indicatorColor: scheme.secondaryContainer,
        indicatorShape: control,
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
      cardTheme: card,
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
