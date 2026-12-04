import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_labels.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

/// Cell and header sizes of a table at a zoom level (system text size
/// included, so large text never gets clipped).
class GridMetrics {
  const new({
    required this.cellWidth,
    required this.cellHeight,
    required this.headerWidth,
    required this.headerHeight,
    required this.textScaler,
  });

  factory of(BuildContext context, double zoom) {
    const reference = 16.0;
    final system =
        MediaQuery.textScalerOf(context).scale(reference) / reference;
    final k = zoom * system;
    return GridMetrics(
      cellWidth: AppSizes.gridCellWidth * k,
      cellHeight: AppSizes.gridCellHeight * k,
      headerWidth: AppSizes.gridHeaderWidth * k,
      // Headers are tap targets.
      headerHeight: AppSizes.gridHeaderHeight * (k < 1 ? 1 : k),
      textScaler: TextScaler.linear(k),
    );
  }

  final double cellWidth;
  final double cellHeight;
  final double headerWidth;
  final double headerHeight;

  /// Replaces the system scaler inside the table (it is part of the zoom).
  final TextScaler textScaler;
}

/// A table with pinned header row and column, scrolling both ways. The last
/// row and column hold the "add" buttons.
class GridTable extends StatelessWidget {
  const new({
    required this.grid,
    required this.cells,
    required this.zoom,
    required this.onCellTap,
    required this.onHeaderTap,
    required this.onAddRow,
    required this.onAddColumn,
    this.onCellLongPress,
    this.scrollable = true,
    super.key,
  });

  final Grid grid;
  final Map<(String, String), GridCell> cells;
  final double zoom;
  final bool scrollable;
  final void Function(GridLine row, GridLine column) onCellTap;

  /// Opens the full cell editor (long press, right click).
  final void Function(GridLine row, GridLine column)? onCellLongPress;
  final void Function(GridAxis axis, GridLine line, Offset position)
  onHeaderTap;
  final VoidCallback onAddRow;
  final VoidCallback onAddColumn;

  static ValueKey<String> cellKey(String rowId, String columnId) =>
      ValueKey('grid.cell.$rowId.$columnId');
  static ValueKey<String> headerKey(GridAxis axis, String lineId) =>
      ValueKey('grid.header.${axis.name}.$lineId');
  static const ValueKey<String> addRowKey = ValueKey('grid.addRow');
  static const ValueKey<String> addColumnKey = ValueKey('grid.addColumn');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final m = GridMetrics.of(context, zoom);
    final rows = grid.rows;
    final columns = grid.columns;
    final physics = scrollable ? null : const NeverScrollableScrollPhysics();

    Span span(double extent) => Span(extent: FixedSpanExtent(extent));

    TableViewCell cell(BuildContext context, TableVicinity v) {
      final r = v.row - 1;
      final c = v.column - 1;
      final isAddRow = r == rows.length;
      final isAddColumn = c == columns.length;
      final Widget child;
      if (r < 0 && c < 0) {
        child = const GridCorner();
      } else if (r < 0) {
        child = isAddColumn
            ? GridAddButton(
                key: addColumnKey,
                tooltip: l10n.gridAddColumn,
                onPressed: onAddColumn,
              )
            : GridHeaderBox(
                key: headerKey(GridAxis.column, columns[c].id),
                label: columns[c].label,
                onTap: (p) => onHeaderTap(GridAxis.column, columns[c], p),
              );
      } else if (c < 0) {
        child = isAddRow
            ? GridAddButton(
                key: addRowKey,
                tooltip: l10n.gridAddRow,
                onPressed: onAddRow,
              )
            : GridHeaderBox(
                key: headerKey(GridAxis.row, rows[r].id),
                label: rows[r].label,
                onTap: (p) => onHeaderTap(GridAxis.row, rows[r], p),
              );
      } else if (isAddRow || isAddColumn) {
        child = const SizedBox.shrink();
      } else {
        final row = rows[r];
        final column = columns[c];
        final content = cells[(row.id, column.id)];
        final longPress = onCellLongPress;
        child = GridCellBox(
          key: cellKey(row.id, column.id),
          cell: content,
          type: column.type,
          tag: grid.tag(content?.tagId),
          semanticLabel: (text) =>
              l10n.gridCellLabel(row.label, column.label, text),
          onTap: () => onCellTap(row, column),
          onLongPress: longPress == null ? null : () => longPress(row, column),
        );
      }
      return TableViewCell(child: child);
    }

    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: m.textScaler),
      child: TableView.builder(
        pinnedRowCount: 1,
        pinnedColumnCount: 1,
        rowCount: rows.length + 2,
        columnCount: columns.length + 2,
        diagonalDragBehavior: DiagonalDragBehavior.free,
        verticalDetails: ScrollableDetails.vertical(physics: physics),
        horizontalDetails: ScrollableDetails.horizontal(physics: physics),
        rowBuilder: (i) => span(switch (i) {
          0 => m.headerHeight,
          _ when i == rows.length + 1 => AppSizes.minTapTarget,
          _ => m.cellHeight,
        }),
        columnBuilder: (i) => span(switch (i) {
          0 => m.headerWidth,
          _ when i == columns.length + 1 => AppSizes.minTapTarget,
          _ => m.cellWidth,
        }),
        cellBuilder: cell,
      ),
    );
  }
}

Border _gridLines(BuildContext context) {
  final side = BorderSide(color: context.colorScheme.outlineVariant);
  return Border(right: side, bottom: side);
}

/// Top-left corner of a table.
class GridCorner extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colorScheme.surfaceContainerHigh,
      border: _gridLines(context),
    ),
  );
}

/// A row or column header; [onTap] gets the tap position (for a menu).
class GridHeaderBox extends StatelessWidget {
  const new({required this.label, this.onTap, super.key});

  final String label;
  final ValueChanged<Offset>? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tap = onTap;
    return Material(
      color: context.colorScheme.surfaceContainerHigh,
      child: Semantics(
        button: tap != null,
        label: tap == null ? label : l10n.gridHeaderLabel(label),
        excludeSemantics: true,
        child: InkWell(
          onTapUp: tap == null ? null : (d) => tap(d.globalPosition),
          onTap: tap == null ? null : () {},
          child: DecoratedBox(
            decoration: BoxDecoration(border: _gridLines(context)),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xs),
              child: Center(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: context.colors.tables,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A cell on its color: tick box, emoji + text, tag and date stacked in
/// the middle; a corner mark when it has a note.
class GridCellBox extends StatelessWidget {
  const new({
    required this.cell,
    this.type = GridCellType.text,
    this.tag,
    this.onTap,
    this.onLongPress,
    this.semanticLabel,
    super.key,
  });

  final GridCell? cell;

  /// Its column's type: a tick-box column shows an empty box.
  final GridCellType type;

  /// The cell's tag, resolved from the table.
  final GridTag? tag;
  final VoidCallback? onTap;

  /// Opens the full editor (long press, right click).
  final VoidCallback? onLongPress;
  final String Function(String text)? semanticLabel;

  static const ValueKey<String> noteMarkKey = ValueKey('grid.cell.note');

  /// What a screen reader says about the content (text, tag, date, box).
  static String describe(
    AppLocalizations l10n,
    GridCell? cell,
    GridTag? tag,
    GridCellType type,
  ) {
    final checked = _checked(cell, type);
    final date = cell?.date;
    return [
      if (checked == true) l10n.gridCellDone,
      if (checked == false) l10n.gridCellNotDone,
      ?cell?.emoji,
      if (cell?.text case final t? when t.isNotEmpty) t,
      ?tag?.label,
      if (date != null)
        DateFormat.MMMMd(l10n.localeName)
            .format(DateTime(date.year, date.month, date.day)),
      if (cell?.note != null) l10n.gridCellHasNote,
    ].join(', ');
  }

  /// The tick box shown: the cell's own, or an empty one in a tick-box
  /// column; `null` = none.
  static bool? _checked(GridCell? cell, GridCellType type) {
    if (cell?.checked case final checked?) return checked;
    if (type == GridCellType.checkbox) return false;
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final c = cell;
    final label = semanticLabel;
    final checked = _checked(c, type);
    final onSurface = context.colorScheme.onSurface;
    final small = context.textTheme.bodySmall?.copyWith(color: onSurface);
    final title = [
      ?c?.emoji,
      if (c?.text case final t? when t.isNotEmpty) t,
    ].join(' ');
    final date = c?.date;
    final t = tag;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (checked != null)
          Icon(
            checked ? Icons.check_box : Icons.check_box_outline_blank,
            size: AppSizes.iconSm,
            color: checked
                ? context.colors.tables
                : context.colorScheme.outline,
          ),
        if (title.isNotEmpty)
          Flexible(
            child: Text(
              title,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: checked ?? false
                  ? small?.copyWith(
                      decoration: TextDecoration.lineThrough,
                      color: context.colorScheme.onSurfaceVariant,
                    )
                  : small,
            ),
          ),
        if (t != null) _TagChip(tag: t),
        if (date != null)
          Text(
            DateFormat.MMMd(l10n.localeName)
                .format(DateTime(date.year, date.month, date.day)),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.labelSmall?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
      ],
    );

    return Material(
      color:
          c?.color.background(context, context.colorScheme.surface) ??
          context.colorScheme.surface,
      child: Semantics(
        button: onTap != null,
        label: label?.call(describe(l10n, c, t, type)),
        excludeSemantics: label != null,
        child: InkWell(
          onTap: onTap,
          onLongPress: onLongPress,
          onSecondaryTap: onLongPress,
          child: DecoratedBox(
            decoration: BoxDecoration(border: _gridLines(context)),
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.xs),
                  child: Center(child: content),
                ),
                if (c?.note != null)
                  PositionedDirectional(
                    key: noteMarkKey,
                    top: 0,
                    end: 0,
                    child: _NoteMark(color: context.colors.tables),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A table tag: its label on a tint of its color.
class _TagChip extends StatelessWidget {
  const new({required this.tag});

  final GridTag tag;

  @override
  Widget build(BuildContext context) => GridTagChip(tag: tag, dense: true);
}

/// A tag as a small rounded label (cells, editor, tag list).
class GridTagChip extends StatelessWidget {
  const new({required this.tag, this.dense = false, super.key});

  final GridTag tag;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final hue = (tag.color as GridCellColor?).swatch(context);
    return Container(
      margin: const EdgeInsets.only(top: AppSpacing.xs / 2),
      padding: EdgeInsets.symmetric(
        horizontal: dense ? AppSpacing.xs : AppSpacing.sm,
        vertical: dense ? 0 : AppSpacing.xs / 2,
      ),
      decoration: BoxDecoration(
        color: (tag.color as GridCellColor?).background(
          context,
          context.colorScheme.surfaceContainerHighest,
        ),
        border: Border.all(color: hue),
        borderRadius: BorderRadius.circular(AppRadius.full),
      ),
      child: Text(
        tag.label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: context.textTheme.labelSmall?.copyWith(
          color: context.colorScheme.onSurface,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

/// The folded-corner mark of a cell with a note.
class _NoteMark extends StatelessWidget {
  const new({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size.square(AppSizes.gridNoteMark),
    painter: _CornerPainter(color),
  );
}

class _CornerPainter extends CustomPainter {
  const new(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_CornerPainter old) => old.color != color;
}

/// The "+" at the end of the header row / column.
class GridAddButton extends StatelessWidget {
  const new({required this.tooltip, required this.onPressed, super.key});

  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.colorScheme.surfaceContainerHigh,
    child: Center(
      child: IconButton(
        tooltip: tooltip,
        icon: const Icon(Icons.add),
        color: context.colors.tables,
        onPressed: onPressed,
      ),
    ),
  );
}
