import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_labels.dart';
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
    this.scrollable = true,
    super.key,
  });

  final Grid grid;
  final Map<(String, String), GridCell> cells;
  final double zoom;
  final bool scrollable;
  final void Function(GridLine row, GridLine column) onCellTap;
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
        child = GridCellBox(
          key: cellKey(row.id, column.id),
          cell: cells[(row.id, column.id)],
          semanticLabel: (text) =>
              l10n.gridCellLabel(row.label, column.label, text),
          onTap: () => onCellTap(row, column),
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

/// A cell: its text centered on its color.
class GridCellBox extends StatelessWidget {
  const new({required this.cell, this.onTap, this.semanticLabel, super.key});

  final GridCell? cell;
  final VoidCallback? onTap;
  final String Function(String text)? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final text = cell?.text ?? '';
    final label = semanticLabel;
    return Material(
      color:
          cell?.color.background(context, context.colorScheme.surface) ??
          context.colorScheme.surface,
      child: Semantics(
        button: onTap != null,
        label: label?.call(text),
        excludeSemantics: label != null,
        child: InkWell(
          onTap: onTap,
          child: DecoratedBox(
            decoration: BoxDecoration(border: _gridLines(context)),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xs),
              child: Center(
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.bodySmall?.copyWith(
                    color: context.colorScheme.onSurface,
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
