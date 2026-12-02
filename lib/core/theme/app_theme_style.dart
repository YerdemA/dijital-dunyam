/// The user-selectable visual styles (Faz 2 decision, 2026-12-02).
///
/// Stored by [name] in the settings table: never rename a value without a
/// migration of the stored string.
enum AppThemeStyle {
  /// "Sakin" — minimal and calm.
  calm,

  /// "Sıcak" — warm and pastel.
  warm,

  /// "Lüks" — dark and premium.
  luxe;

  static const AppThemeStyle fallback = AppThemeStyle.calm;

  /// Parses a stored value; unknown or missing values fall back to [fallback].
  static AppThemeStyle parse(String? value) =>
      values.firstWhere((s) => s.name == value, orElse: () => fallback);
}
