import 'package:flutter/material.dart';

/// Typography tokens.
abstract final class AppTypography {
  /// Font family for the whole app. `null` = platform default.
  ///
  /// The plan is to bundle a single family (e.g. Inter/Manrope) once the
  /// visual direction is decided; set it here when that happens.
  static const String? fontFamily = null;

  /// Applies app-wide tweaks on top of the Material 3 type scale.
  static TextTheme apply(TextTheme base) {
    return base
        // The token is intentionally null until a font family is chosen.
        // ignore: avoid_redundant_argument_values
        .apply(fontFamily: fontFamily)
        .copyWith(
          titleLarge: base.titleLarge?.copyWith(fontWeight: FontWeight.w600),
          titleMedium: base.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        );
  }
}
