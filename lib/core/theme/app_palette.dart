import 'package:material_ui/material_ui.dart';

/// Raw colors of one visual style — the ONLY place where hex color values
/// live (CLAUDE.md "Tema").
///
/// Screens never reference palettes directly: they read semantic colors via
/// `context.colorScheme` or `context.colors`.
@immutable
class StylePalette {
  const new({
    required this.seed,
    required this.schemeVariant,
    required this.backgroundLight,
    required this.backgroundDark,
    required this.light,
    required this.dark,
  });

  /// Seed of the Material 3 color scheme.
  final Color seed;

  /// How strongly the seed's chroma carries into the scheme.
  final DynamicSchemeVariant schemeVariant;

  /// App canvas behind cards and navigation.
  final Color backgroundLight;
  final Color backgroundDark;

  /// Module accents per brightness.
  final ModuleAccents light;
  final ModuleAccents dark;
}

/// One accent color per module.
@immutable
class ModuleAccents {
  const new({
    required this.notes,
    required this.lists,
    required this.calendar,
    required this.birthdays,
    required this.routines,
    required this.tables,
    required this.tasks,
    required this.diagrams,
  });

  final Color notes;
  final Color lists;
  final Color calendar;
  final Color birthdays;
  final Color routines;
  final Color tables;
  final Color tasks;

  /// Şemalar (Faz 11).
  final Color diagrams;
}

/// The three selectable palettes.
abstract final class AppPalette {
  /// "Sakin": cool neutral greys, accents only as small highlights.
  static const StylePalette calm = StylePalette(
    seed: Color(0xFF5B6B7F),
    schemeVariant: DynamicSchemeVariant.neutral,
    backgroundLight: Color(0xFFF6F7F9),
    backgroundDark: Color(0xFF0E1013),
    light: ModuleAccents(
      notes: Color(0xFFB08A2E),
      lists: Color(0xFF7A5BA8),
      calendar: Color(0xFF3F6FB0),
      birthdays: Color(0xFFB0506A),
      routines: Color(0xFF3E8A5C),
      tables: Color(0xFF2F8790),
      tasks: Color(0xFFC06A32),
      diagrams: Color(0xFF5560B0),
    ),
    dark: ModuleAccents(
      notes: Color(0xFFE2BE68),
      lists: Color(0xFFB79CE0),
      calendar: Color(0xFF8DB3EA),
      birthdays: Color(0xFFEA97AC),
      routines: Color(0xFF86CC9F),
      tables: Color(0xFF7FCBD3),
      tasks: Color(0xFFF0A878),
      diagrams: Color(0xFFA3AAEA),
    ),
  );

  /// "Sıcak": cream / sand canvas, soft terracotta seed, pastel accents.
  static const StylePalette warm = StylePalette(
    seed: Color(0xFFC0785A),
    schemeVariant: DynamicSchemeVariant.tonalSpot,
    backgroundLight: Color(0xFFFBF6EF),
    backgroundDark: Color(0xFF1B1613),
    light: ModuleAccents(
      notes: Color(0xFFB9822B),
      lists: Color(0xFF94679F),
      calendar: Color(0xFF4F7BA3),
      birthdays: Color(0xFFC0606F),
      routines: Color(0xFF5E9152),
      tables: Color(0xFF3F8C86),
      tasks: Color(0xFFC46E3A),
      diagrams: Color(0xFF62659F),
    ),
    dark: ModuleAccents(
      notes: Color(0xFFEBC47A),
      lists: Color(0xFFD5B3E0),
      calendar: Color(0xFFA6C4E3),
      birthdays: Color(0xFFF2AAB4),
      routines: Color(0xFFAAD49C),
      tables: Color(0xFF94D2CB),
      tasks: Color(0xFFF5B98F),
      diagrams: Color(0xFFB9BBE8),
    ),
  );

  /// "Lüks": near-black canvas (ivory in light mode), champagne-gold seed,
  /// jewel-tone accents. Dark is the default mode for this style.
  static const StylePalette luxe = StylePalette(
    seed: Color(0xFFB8955A),
    schemeVariant: DynamicSchemeVariant.fidelity,
    backgroundLight: Color(0xFFF7F5F0),
    backgroundDark: Color(0xFF09090B),
    light: ModuleAccents(
      notes: Color(0xFF9C7A28),
      lists: Color(0xFF6A4C9C),
      calendar: Color(0xFF2E5B98),
      birthdays: Color(0xFF9A3552),
      routines: Color(0xFF2D7552),
      tables: Color(0xFF1F717C),
      tasks: Color(0xFFA4552A),
      diagrams: Color(0xFF3F4796),
    ),
    dark: ModuleAccents(
      notes: Color(0xFFDDBB6E),
      lists: Color(0xFFB9A0E6),
      calendar: Color(0xFF8AAEEA),
      birthdays: Color(0xFFE88FA8),
      routines: Color(0xFF82CDA2),
      tables: Color(0xFF72C6CE),
      tasks: Color(0xFFE9A273),
      diagrams: Color(0xFF9AA1EC),
    ),
  );

  /// Note background hues by `NoteColor` name, shared by every style. The UI
  /// mixes them into the surface ([noteTintLight] / [noteTintDark]), so they
  /// fit each style and brightness without per-style values.
  static const Map<String, Color> noteHues = {
    'yellow': Color(0xFFF2C94C),
    'orange': Color(0xFFF2994A),
    'red': Color(0xFFE5675C),
    'pink': Color(0xFFE77FB3),
    'purple': Color(0xFF9B7FE0),
    'blue': Color(0xFF5B9BE6),
    'teal': Color(0xFF3FB8AF),
    'green': Color(0xFF6FBF73),
    'grey': Color(0xFF9AA1AB),
  };

  /// Event color categories (`EventColor` names) use the note hues.
  static Map<String, Color> get eventHues => noteHues;

  /// Share of the hue in a note background.
  static const double noteTintLight = 0.28;
  static const double noteTintDark = 0.22;

  /// Google's "G" mark (brand colors, fixed in every style and mode).
  static const Color googleBlue = Color(0xFF4285F4);
  static const Color googleRed = Color(0xFFEA4335);
  static const Color googleYellow = Color(0xFFFBBC05);
  static const Color googleGreen = Color(0xFF34A853);
}
