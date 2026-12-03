import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/color_swatch_button.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_labels.dart';
import 'package:material_ui/material_ui.dart';

/// Keys of the cell dialog.
abstract final class GridCellDialogKeys {
  static const ValueKey<String> field = ValueKey('gridCell.field');
  static const ValueKey<String> save = ValueKey('gridCell.save');
  static const ValueKey<String> clear = ValueKey('gridCell.clear');
  static ValueKey<String> color(GridCellColor? color) =>
      ValueKey('gridCell.color.${color?.name ?? 'none'}');
}

/// Edits a cell's text and color. Returns the new content, or `null` when
/// cancelled. "Temizle" returns an empty cell.
Future<({String text, GridCellColor? color})?> showGridCellDialog(
  BuildContext context, {
  required String title,
  required String text,
  required GridCellColor? color,
}) => showDialog(
  context: context,
  builder: (_) => _GridCellDialog(title: title, text: text, color: color),
);

class _GridCellDialog extends StatefulWidget {
  const new({required this.title, required this.text, required this.color});

  final String title;
  final String text;
  final GridCellColor? color;

  @override
  State<_GridCellDialog> createState() => _GridCellDialogState();
}

class _GridCellDialogState extends State<_GridCellDialog> {
  late final _controller = TextEditingController(
    text: widget.text,
  )..selection = TextSelection(baseOffset: 0, extentOffset: widget.text.length);
  late GridCellColor? _color = widget.color;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() =>
      Navigator.of(context).pop((text: _controller.text.trim(), color: _color));

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(widget.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      scrollable: true,
      content: SizedBox(
        width: AppSizes.readableMaxWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: GridCellDialogKeys.field,
              controller: _controller,
              autofocus: true,
              minLines: 1,
              maxLines: 4,
              maxLength: GridLimits.maxCellText,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(hintText: l10n.gridCellHint),
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(l10n.gridCellColor, style: context.textTheme.labelLarge),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              children: [
                for (final c in <GridCellColor?>[null, ...GridCellColor.values])
                  ColorSwatchButton(
                    key: GridCellDialogKeys.color(c),
                    color: c.swatch(context),
                    label: c.label(l10n),
                    selected: c == _color,
                    onTap: () => setState(() => _color = c),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: GridCellDialogKeys.clear,
          onPressed: () => Navigator.of(context).pop((text: '', color: null)),
          child: Text(l10n.gridCellClear),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: GridCellDialogKeys.save,
          onPressed: _save,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
