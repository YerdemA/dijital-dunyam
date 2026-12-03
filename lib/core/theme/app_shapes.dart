import 'dart:ui' show lerpDouble;

import 'package:dijital_dunyam/core/theme/app_theme_style.dart';
import 'package:material_ui/material_ui.dart';

/// Corner radius scale of the active style.
///
/// Radii differ per [AppThemeStyle] (warm is rounder, luxe is crisper), so
/// screens read them from the theme: `context.shapes.mdAll`. Only the
/// style-independent pill radius stays a constant (`AppRadius.full`).
@immutable
class AppShapes extends ThemeExtension<AppShapes> {
  const new({required this.sm, required this.md, required this.lg});

  factory of(AppThemeStyle style) => switch (style) {
    AppThemeStyle.calm => const AppShapes(sm: 8, md: 12, lg: 20),
    AppThemeStyle.warm => const AppShapes(sm: 12, md: 18, lg: 28),
    AppThemeStyle.luxe => const AppShapes(sm: 6, md: 10, lg: 16),
  };

  final double sm;
  final double md;
  final double lg;

  BorderRadius get smAll => BorderRadius.all(Radius.circular(sm));
  BorderRadius get mdAll => BorderRadius.all(Radius.circular(md));
  BorderRadius get lgAll => BorderRadius.all(Radius.circular(lg));

  @override
  AppShapes copyWith({double? sm, double? md, double? lg}) =>
      AppShapes(sm: sm ?? this.sm, md: md ?? this.md, lg: lg ?? this.lg);

  @override
  AppShapes lerp(covariant AppShapes? other, double t) {
    if (other == null) return this;
    return AppShapes(
      sm: lerpDouble(sm, other.sm, t)!,
      md: lerpDouble(md, other.md, t)!,
      lg: lerpDouble(lg, other.lg, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppShapes && other.sm == sm && other.md == md && other.lg == lg;

  @override
  int get hashCode => Object.hash(sm, md, lg);
}
