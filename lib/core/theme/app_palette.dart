import 'package:flutter/painting.dart';

/// Raw color palette — the ONLY place where hex color values live.
///
/// The visual direction is not final yet (see DURUM.md "Bekleyen kararlar").
/// This is a temporary neutral palette; to re-skin the app, change the values
/// here. Screens never reference this class directly: they read semantic
/// colors via `Theme.of(context).colorScheme` or `context.colors`.
abstract final class AppPalette {
  /// Seed for the Material 3 color scheme (muted blue-grey).
  static const Color seed = Color(0xFF5B6B7F);

  // Neutral scale (cool grey).
  static const Color neutral0 = Color(0xFFFFFFFF);
  static const Color neutral50 = Color(0xFFF6F7F9);
  static const Color neutral100 = Color(0xFFECEEF1);
  static const Color neutral200 = Color(0xFFDADDE2);
  static const Color neutral700 = Color(0xFF3A3F47);
  static const Color neutral800 = Color(0xFF24282E);
  static const Color neutral900 = Color(0xFF16191D);
  static const Color neutral950 = Color(0xFF0E1013);

  // Module accents — light theme variants.
  static const Color notesLight = Color(0xFFB08A2E);
  static const Color listsLight = Color(0xFF7A5BA8);
  static const Color calendarLight = Color(0xFF3F6FB0);
  static const Color birthdaysLight = Color(0xFFB0506A);
  static const Color routinesLight = Color(0xFF3E8A5C);
  static const Color tablesLight = Color(0xFF2F8790);

  // Module accents — dark theme variants (lighter for contrast).
  static const Color notesDark = Color(0xFFE2BE68);
  static const Color listsDark = Color(0xFFB79CE0);
  static const Color calendarDark = Color(0xFF8DB3EA);
  static const Color birthdaysDark = Color(0xFFEA97AC);
  static const Color routinesDark = Color(0xFF86CC9F);
  static const Color tablesDark = Color(0xFF7FCBD3);
}
