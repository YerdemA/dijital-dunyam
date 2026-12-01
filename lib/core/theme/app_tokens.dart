/// Non-color design tokens: spacing, radius, sizes, motion.
///
/// Screens must use these instead of literal numbers.
library;

import 'package:flutter/widgets.dart';

/// 4/8-based spacing scale.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
}

/// Corner radius scale.
abstract final class AppRadius {
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 20;
  static const double full = 999;

  static const BorderRadius smAll = BorderRadius.all(Radius.circular(sm));
  static const BorderRadius mdAll = BorderRadius.all(Radius.circular(md));
  static const BorderRadius lgAll = BorderRadius.all(Radius.circular(lg));
}

/// Component sizes.
abstract final class AppSizes {
  /// Minimum interactive target (accessibility).
  static const double minTapTarget = 48;
  static const double iconSm = 20;
  static const double iconMd = 24;
  static const double iconLg = 32;
  static const double emptyStateIcon = 64;

  /// Max width for readable centered content (e.g. empty states).
  static const double readableMaxWidth = 420;

  /// Width of the extended navigation rail.
  static const double railExtendedWidth = 220;
}

/// Animation durations (CLAUDE.md: 150–300 ms) and curves.
abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 300);
  static const Curve standard = Curves.easeOutCubic;
}
