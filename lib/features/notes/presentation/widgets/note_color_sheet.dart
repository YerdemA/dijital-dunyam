import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/notes/presentation/note_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Lets the user pick a note color. Returns `null` when dismissed, otherwise
/// the choice (whose `color` may be `null` = no color).
Future<({NoteColor? color})?> showNoteColorSheet(
  BuildContext context, {
  required NoteColor? current,
}) {
  return showModalBottomSheet<({NoteColor? color})>(
    context: context,
    // Above the navigation bar, not inside the tab.
    useRootNavigator: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => _NoteColorSheet(current: current),
  );
}

class _NoteColorSheet extends StatelessWidget {
  const new({required this.current});

  final NoteColor? current;

  static ValueKey<String> swatchKey(NoteColor? color) =>
      ValueKey('noteColor.${color?.name ?? 'none'}');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(l10n.noteColor, style: context.textTheme.titleLarge),
          const SizedBox(height: AppSpacing.lg),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final color in <NoteColor?>[null, ...NoteColor.values])
                _Swatch(
                  key: swatchKey(color),
                  color: color,
                  selected: color == current,
                  onTap: () => Navigator.of(context).pop((color: color)),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  const new({
    required this.color,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final NoteColor? color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    return Tooltip(
      message: color.label(context.l10n),
      child: Semantics(
        selected: selected,
        button: true,
        label: color.label(context.l10n),
        child: InkResponse(
          onTap: onTap,
          radius: AppSizes.minTapTarget / 2,
          child: Container(
            width: AppSizes.minTapTarget,
            height: AppSizes.minTapTarget,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: noteSwatch(context, color),
              border: Border.all(
                color: selected ? scheme.primary : scheme.outlineVariant,
                width: selected ? AppSizes.selectedBorder : AppSizes.hairline,
              ),
            ),
            child: selected
                ? Icon(Icons.check, color: scheme.onSurface)
                : color == null
                ? Icon(
                    Icons.format_color_reset_outlined,
                    color: scheme.onSurfaceVariant,
                  )
                : null,
          ),
        ),
      ),
    );
  }
}
