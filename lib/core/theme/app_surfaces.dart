import 'dart:ui' show lerpDouble;

import 'package:dijital_dunyam/core/theme/app_theme_style.dart';
import 'package:material_ui/material_ui.dart';

/// How a style draws cards.
enum CardSurface {
  /// Flat with a hairline outline (calm).
  outlined,

  /// Borderless with a soft, low shadow (warm).
  raised,

  /// A fine accent-tinted frame (luxe).
  framed,
}

/// How a style decorates the picture of an empty list.
enum EmptyBackdrop {
  /// A thin ring (calm).
  ring,

  /// A soft filled circle (warm).
  blob,

  /// Two fine concentric rings (luxe).
  doubleRing,
}

/// Surface treatment of the active style: what makes the three styles look
/// different beyond their colors. Read with `context.surfaces`.
@immutable
class AppSurfaces extends ThemeExtension<AppSurfaces> {
  const new({
    required this.card,
    required this.cardElevation,
    required this.frameAlpha,
    required this.empty,
    required this.emptyAlpha,
  });

  factory of(AppThemeStyle style) => switch (style) {
    AppThemeStyle.calm => const AppSurfaces(
      card: CardSurface.outlined,
      cardElevation: 0,
      frameAlpha: 0,
      empty: EmptyBackdrop.ring,
      emptyAlpha: 0.35,
    ),
    AppThemeStyle.warm => const AppSurfaces(
      card: CardSurface.raised,
      cardElevation: 1.5,
      frameAlpha: 0,
      empty: EmptyBackdrop.blob,
      emptyAlpha: 0.14,
    ),
    AppThemeStyle.luxe => const AppSurfaces(
      card: CardSurface.framed,
      cardElevation: 0,
      frameAlpha: 0.35,
      empty: EmptyBackdrop.doubleRing,
      emptyAlpha: 0.45,
    ),
  };

  final CardSurface card;

  /// Shadow depth of [CardSurface.raised] cards.
  final double cardElevation;

  /// Share of the primary color in a [CardSurface.framed] frame.
  final double frameAlpha;

  final EmptyBackdrop empty;

  /// Share of the accent in the empty-state backdrop.
  final double emptyAlpha;

  @override
  AppSurfaces copyWith({
    CardSurface? card,
    double? cardElevation,
    double? frameAlpha,
    EmptyBackdrop? empty,
    double? emptyAlpha,
  }) => AppSurfaces(
    card: card ?? this.card,
    cardElevation: cardElevation ?? this.cardElevation,
    frameAlpha: frameAlpha ?? this.frameAlpha,
    empty: empty ?? this.empty,
    emptyAlpha: emptyAlpha ?? this.emptyAlpha,
  );

  @override
  AppSurfaces lerp(covariant AppSurfaces? other, double t) {
    if (other == null) return this;
    final near = t < 0.5 ? this : other;
    return AppSurfaces(
      card: near.card,
      cardElevation: lerpDouble(cardElevation, other.cardElevation, t)!,
      frameAlpha: lerpDouble(frameAlpha, other.frameAlpha, t)!,
      empty: near.empty,
      emptyAlpha: lerpDouble(emptyAlpha, other.emptyAlpha, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppSurfaces &&
      other.card == card &&
      other.cardElevation == cardElevation &&
      other.frameAlpha == frameAlpha &&
      other.empty == empty &&
      other.emptyAlpha == emptyAlpha;

  @override
  int get hashCode =>
      Object.hash(card, cardElevation, frameAlpha, empty, emptyAlpha);
}
