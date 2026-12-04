import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/color_swatch_button.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_labels.dart';
import 'package:material_ui/material_ui.dart';

/// Keys of the look dialogs.
abstract final class GridStyleKeys {
  static ValueKey<String> color(GridCellColor? color) =>
      ValueKey('gridStyle.color.${color?.name ?? 'none'}');
  static const ValueKey<String> bold = ValueKey('gridStyle.bold');
  static ValueKey<String> align(GridAlign align) =>
      ValueKey('gridStyle.align.${align.name}');
  static ValueKey<String> textSize(GridTextSize size) =>
      ValueKey('gridStyle.textSize.${size.name}');
  static const ValueKey<String> size = ValueKey('gridStyle.size');
  static const ValueKey<String> save = ValueKey('gridStyle.save');
  static ValueKey<String> theme(GridTheme theme) =>
      ValueKey('gridStyle.theme.${theme.name}');
  static ValueKey<String> headerColor(GridCellColor? color) =>
      ValueKey('gridStyle.header.${color?.name ?? 'none'}');
  static ValueKey<String> show(String lineId) =>
      ValueKey('gridStyle.show.$lineId');
  static const ValueKey<String> rowsMore = ValueKey('gridMerge.rows.more');
  static const ValueKey<String> rowsLess = ValueKey('gridMerge.rows.less');
  static const ValueKey<String> columnsMore = ValueKey('gridMerge.cols.more');
  static const ValueKey<String> columnsLess = ValueKey('gridMerge.cols.less');
  static const ValueKey<String> merge = ValueKey('gridMerge.save');
  static const ValueKey<String> unmerge = ValueKey('gridMerge.unmerge');
}

Widget _section(BuildContext context, String text) => Padding(
  padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
  child: Text(text, style: context.textTheme.labelLarge),
);

/// Edits a row's or column's look and size; returns the changed line, or
/// `null` when cancelled.
Future<GridLine?> showGridLineLookDialog(
  BuildContext context,
  GridAxis axis,
  GridLine line,
) => showDialog(
  context: context,
  builder: (_) => _LineLookDialog(axis: axis, line: line),
);

class _LineLookDialog extends StatefulWidget {
  const new({required this.axis, required this.line});

  final GridAxis axis;
  final GridLine line;

  @override
  State<_LineLookDialog> createState() => _LineLookDialogState();
}

class _LineLookDialogState extends State<_LineLookDialog> {
  late GridLine _line = widget.line;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final isRow = widget.axis == GridAxis.row;
    final percent = l10n.gridPercent((_line.size * 100).round());
    return AlertDialog(
      title: Text(isRow ? l10n.gridRowLookTitle : l10n.gridColumnLookTitle),
      scrollable: true,
      content: SizedBox(
        width: AppSizes.readableMaxWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _section(context, l10n.gridLookColor),
            Wrap(
              children: [
                for (final c in <GridCellColor?>[null, ...GridCellColor.values])
                  ColorSwatchButton(
                    key: GridStyleKeys.color(c),
                    color: c.swatch(context),
                    label: c.label(l10n),
                    selected: c == _line.color,
                    onTap: () =>
                        setState(() => _line = _line.copyWith(color: c)),
                  ),
              ],
            ),
            SwitchListTile(
              key: GridStyleKeys.bold,
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.gridLookBold),
              value: _line.bold,
              onChanged: (v) => setState(() => _line = _line.copyWith(bold: v)),
            ),
            _section(context, l10n.gridLookAlign),
            SegmentedButton<GridAlign>(
              showSelectedIcon: false,
              segments: [
                for (final (a, icon, label) in [
                  (
                    GridAlign.start,
                    Icons.format_align_left,
                    l10n.gridAlignStart,
                  ),
                  (
                    GridAlign.center,
                    Icons.format_align_center,
                    l10n.gridAlignCenter,
                  ),
                  (GridAlign.end, Icons.format_align_right, l10n.gridAlignEnd),
                ])
                  ButtonSegment(
                    value: a,
                    icon: Icon(icon, key: GridStyleKeys.align(a)),
                    tooltip: label,
                  ),
              ],
              selected: {_line.align},
              onSelectionChanged: (v) =>
                  setState(() => _line = _line.copyWith(align: v.single)),
            ),
            _section(context, l10n.gridLookTextSize),
            SegmentedButton<GridTextSize>(
              showSelectedIcon: false,
              segments: [
                for (final (t, label) in [
                  (GridTextSize.small, l10n.gridTextSmall),
                  (GridTextSize.normal, l10n.gridTextNormal),
                  (GridTextSize.large, l10n.gridTextLarge),
                ])
                  ButtonSegment(
                    value: t,
                    label: Text(label, key: GridStyleKeys.textSize(t)),
                  ),
              ],
              selected: {_line.textSize},
              onSelectionChanged: (v) =>
                  setState(() => _line = _line.copyWith(textSize: v.single)),
            ),
            _section(context, '${l10n.gridLookSize} · $percent'),
            Slider(
              key: GridStyleKeys.size,
              value: _line.size,
              min: GridLimits.minSize,
              max: GridLimits.maxSize,
              divisions: ((GridLimits.maxSize - GridLimits.minSize) / 0.25)
                  .round(),
              label: percent,
              onChanged: (v) => setState(() => _line = _line.copyWith(size: v)),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: GridStyleKeys.save,
          onPressed: () => Navigator.of(context).pop(_line),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

/// Picks the table's theme and header color; `null` when cancelled.
Future<({GridTheme theme, GridCellColor? headerColor})?> showGridThemeDialog(
  BuildContext context,
  GridStyle style,
) => showDialog(
  context: context,
  builder: (_) => _ThemeDialog(style: style),
);

class _ThemeDialog extends StatefulWidget {
  const new({required this.style});

  final GridStyle style;

  @override
  State<_ThemeDialog> createState() => _ThemeDialogState();
}

class _ThemeDialogState extends State<_ThemeDialog> {
  late GridTheme _theme = widget.style.theme;
  late GridCellColor? _header = widget.style.headerColor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    String name(GridTheme t) => switch (t) {
      GridTheme.plain => l10n.gridThemePlain,
      GridTheme.banded => l10n.gridThemeBanded,
      GridTheme.accent => l10n.gridThemeAccent,
      GridTheme.colorful => l10n.gridThemeColorful,
    };
    return AlertDialog(
      title: Text(l10n.gridTableLook),
      scrollable: true,
      content: SizedBox(
        width: AppSizes.readableMaxWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final t in GridTheme.values)
                  ChoiceChip(
                    key: GridStyleKeys.theme(t),
                    label: Text(name(t)),
                    selected: t == _theme,
                    onSelected: (_) => setState(() => _theme = t),
                  ),
              ],
            ),
            _section(context, l10n.gridHeaderColor),
            Wrap(
              children: [
                for (final c in <GridCellColor?>[null, ...GridCellColor.values])
                  ColorSwatchButton(
                    key: GridStyleKeys.headerColor(c),
                    color: c.swatch(context),
                    label: c == null
                        ? l10n.gridHeaderColorTheme
                        : c.label(l10n),
                    selected: c == _header,
                    onTap: () => setState(() => _header = c),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: GridStyleKeys.save,
          onPressed: () =>
              Navigator.of(context).pop((theme: _theme, headerColor: _header)),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

/// Hidden columns with a "Göster" button each; [onShow] brings one back.
class GridHiddenColumnsDialog extends StatelessWidget {
  const new({required this.columns, required this.onShow, super.key});

  final List<GridLine> columns;
  final ValueChanged<GridLine> onShow;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.gridHiddenColumnsTitle),
      scrollable: true,
      content: SizedBox(
        width: AppSizes.readableMaxWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final c in columns)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.visibility_off_outlined),
                title: Text(c.label),
                trailing: TextButton(
                  key: GridStyleKeys.show(c.id),
                  onPressed: () => onShow(c),
                  child: Text(l10n.gridShowColumn),
                ),
              ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.done),
        ),
      ],
    );
  }
}

/// Picks how many rows (down) and columns (right) a cell spans.
/// [canMerge] says whether a block fits; returns the spans (1 × 1 =
/// unmerge) or `null` when cancelled.
Future<({int rows, int columns})?> showGridMergeDialog(
  BuildContext context, {
  required int rowSpan,
  required int columnSpan,
  required int maxRows,
  required int maxColumns,
  required bool Function(int rows, int columns) canMerge,
}) => showDialog(
  context: context,
  builder: (_) => _MergeDialog(
    rowSpan: rowSpan,
    columnSpan: columnSpan,
    maxRows: maxRows,
    maxColumns: maxColumns,
    canMerge: canMerge,
  ),
);

class _MergeDialog extends StatefulWidget {
  const new({
    required this.rowSpan,
    required this.columnSpan,
    required this.maxRows,
    required this.maxColumns,
    required this.canMerge,
  });

  final int rowSpan;
  final int columnSpan;
  final int maxRows;
  final int maxColumns;
  final bool Function(int rows, int columns) canMerge;

  @override
  State<_MergeDialog> createState() => _MergeDialogState();
}

class _MergeDialogState extends State<_MergeDialog> {
  late int _rows = widget.rowSpan;
  late int _columns = widget.columnSpan;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final fits = widget.canMerge(_rows, _columns);
    Widget stepper(
      String label,
      int value,
      int max,
      Key less,
      Key more,
      ValueChanged<int> set,
    ) => ListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(label),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            key: less,
            tooltip: l10n.gridLessCount,
            icon: const Icon(Icons.remove),
            onPressed: value > 1 ? () => set(value - 1) : null,
          ),
          Text('$value', style: context.textTheme.titleMedium),
          IconButton(
            key: more,
            tooltip: l10n.gridMoreCount,
            icon: const Icon(Icons.add),
            onPressed: value < max ? () => set(value + 1) : null,
          ),
        ],
      ),
    );
    return AlertDialog(
      title: Text(l10n.gridMerge),
      content: SizedBox(
        width: AppSizes.readableMaxWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            stepper(
              l10n.gridMergeRows,
              _rows,
              widget.maxRows,
              GridStyleKeys.rowsLess,
              GridStyleKeys.rowsMore,
              (v) => setState(() => _rows = v),
            ),
            stepper(
              l10n.gridMergeColumns,
              _columns,
              widget.maxColumns,
              GridStyleKeys.columnsLess,
              GridStyleKeys.columnsMore,
              (v) => setState(() => _columns = v),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(
              fits ? l10n.gridMergeHint : l10n.gridMergeBlocked,
              style: context.textTheme.bodySmall?.copyWith(
                color: fits
                    ? context.colorScheme.onSurfaceVariant
                    : context.colorScheme.error,
              ),
            ),
          ],
        ),
      ),
      actions: [
        if (widget.rowSpan > 1 || widget.columnSpan > 1)
          TextButton(
            key: GridStyleKeys.unmerge,
            onPressed: () => Navigator.of(context).pop((rows: 1, columns: 1)),
            child: Text(l10n.gridUnmerge),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: GridStyleKeys.merge,
          onPressed: fits
              ? () =>
                    Navigator.of(context).pop((rows: _rows, columns: _columns))
              : null,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
