import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_palette.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:material_ui/material_ui.dart';

/// Theme-aware note colors.
extension NoteColorTheme on NoteColor? {
  /// Card / editor background: the hue mixed into the current surface, so
  /// it suits every style and brightness. `null` → plain surface.
  Color background(BuildContext context) {
    final scheme = context.colorScheme;
    final base = scheme.surfaceContainerLow;
    final self = this;
    if (self == null) return base;
    final dark = scheme.brightness == Brightness.dark;
    return Color.lerp(
      base,
      self.hue,
      dark ? AppPalette.noteTintDark : AppPalette.noteTintLight,
    )!;
  }

  String label(AppLocalizations l10n) => switch (this) {
    null => l10n.noteColorNone,
    NoteColor.yellow => l10n.noteColorYellow,
    NoteColor.orange => l10n.noteColorOrange,
    NoteColor.red => l10n.noteColorRed,
    NoteColor.pink => l10n.noteColorPink,
    NoteColor.purple => l10n.noteColorPurple,
    NoteColor.blue => l10n.noteColorBlue,
    NoteColor.teal => l10n.noteColorTeal,
    NoteColor.green => l10n.noteColorGreen,
    NoteColor.grey => l10n.noteColorGrey,
  };
}

extension on NoteColor {
  Color get hue => AppPalette.noteHues[name]!;
}

/// Swatch color for the picker (the pure hue, or the surface for none).
Color noteSwatch(BuildContext context, NoteColor? color) => color == null
    ? context.colorScheme.surfaceContainerHighest
    : AppPalette.noteHues[color.name]!;
