import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tables/domain/grid_layout.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_labels.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_look.dart';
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

/// What is being dragged: a row or column header.
typedef GridLineDrag = ({GridAxis axis, String lineId});

/// A table with pinned header row and column, scrolling both ways. The last
/// row and column hold the "add" buttons. Lines have their own sizes and
/// looks, hidden columns are left out and merged cells span their block.
/// A header's outer edge resizes its line; long-press a header to drag the
/// line to another place.
class GridTable extends StatefulWidget {
  const new({
    required this.grid,
    required this.cells,
    required this.zoom,
    required this.onCellTap,
    required this.onHeaderTap,
    required this.onAddRow,
    required this.onAddColumn,
    this.onCellLongPress,
    this.onResize,
    this.onMove,
    this.today,
    this.scrollable = true,
    super.key,
  });

  final Grid grid;

  /// Today's row or column (a day-based table): highlighted.
  final ({GridAxis axis, String lineId})? today;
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

  /// A header edge was dragged: the line's new size (a multiple).
  final void Function(GridAxis axis, GridLine line, double size)? onResize;

  /// A header was dropped on another: move the line to that line's index
  /// (in all lines of the axis, hidden ones included).
  final void Function(GridAxis axis, String lineId, int index)? onMove;

  static ValueKey<String> cellKey(String rowId, String columnId) =>
      ValueKey('grid.cell.$rowId.$columnId');
  static ValueKey<String> headerKey(GridAxis axis, String lineId) =>
      ValueKey('grid.header.${axis.name}.$lineId');
  static ValueKey<String> resizeKey(GridAxis axis, String lineId) =>
      ValueKey('grid.resize.${axis.name}.$lineId');
  static const ValueKey<String> addRowKey = ValueKey('grid.addRow');
  static const ValueKey<String> addColumnKey = ValueKey('grid.addColumn');

  @override
  State<GridTable> createState() => _GridTableState();
}

class _GridTableState extends State<GridTable> {
  /// Cells of today's line get a tint of the tables accent.
  Color _todayTint(
    BuildContext context,
    GridLine row,
    GridLine column,
    Color background,
  ) {
    final today = widget.today;
    if (today == null) return background;
    final hit = switch (today.axis) {
      GridAxis.row => row.id == today.lineId,
      GridAxis.column => column.id == today.lineId,
    };
    return hit
        ? Color.lerp(background, context.colors.tables, AppOpacity.tint)!
        : background;
  }

  /// Size shown while an edge is being dragged.
  ({String lineId, double size})? _resizing;

  double _sizeOf(GridLine line) {
    final r = _resizing;
    return r != null && r.lineId == line.id ? r.size : line.size;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final grid = widget.grid;
    final m = GridMetrics.of(context, widget.zoom);
    final layout = GridLayout.of(grid);
    final rows = layout.rows;
    final columns = layout.columns;
    final style = grid.style;
    final physics = widget.scrollable
        ? null
        : const NeverScrollableScrollPhysics();

    Span span(double extent) => Span(extent: FixedSpanExtent(extent));

    Widget header(GridAxis axis, GridLine line, double base) {
      final resize = widget.onResize;
      final move = widget.onMove;
      final today = widget.today;
      return GridHeaderBox(
        key: GridTable.headerKey(axis, line.id),
        label: line.label,
        style: style,
        axis: axis,
        highlighted:
            today != null && today.axis == axis && today.lineId == line.id,
        onTap: (p) => widget.onHeaderTap(axis, line, p),
        resizeKey: GridTable.resizeKey(axis, line.id),
        onResize: resize == null
            ? null
            : (delta) => setState(() {
                final current = _sizeOf(line);
                _resizing = (
                  lineId: line.id,
                  size: (current + delta / base).clamp(
                    GridLimits.minSize,
                    GridLimits.maxSize,
                  ),
                );
              }),
        onResizeEnd: resize == null
            ? null
            : () {
                final r = _resizing;
                if (r == null) return;
                // Kept until the stored size comes back.
                resize(axis, line, r.size);
              },
        drag: move == null ? null : (axis: axis, lineId: line.id),
        onDrop: move == null
            ? null
            : (dragged) => move(
                axis,
                dragged.lineId,
                grid.lines(axis).indexWhere((l) => l.id == line.id),
              ),
      );
    }

    TableViewCell cell(BuildContext context, TableVicinity v) {
      final r = v.row - 1;
      final c = v.column - 1;
      final isAddRow = r == rows.length;
      final isAddColumn = c == columns.length;
      if (r < 0 && c < 0) {
        return TableViewCell(child: GridCorner(style: style));
      }
      if (r < 0) {
        return TableViewCell(
          child: isAddColumn
              ? GridAddButton(
                  key: GridTable.addColumnKey,
                  tooltip: l10n.gridAddColumn,
                  onPressed: widget.onAddColumn,
                )
              : header(GridAxis.column, columns[c], m.cellWidth),
        );
      }
      if (c < 0) {
        return TableViewCell(
          child: isAddRow
              ? GridAddButton(
                  key: GridTable.addRowKey,
                  tooltip: l10n.gridAddRow,
                  onPressed: widget.onAddRow,
                )
              : header(GridAxis.row, rows[r], m.cellHeight),
        );
      }
      if (isAddRow || isAddColumn) {
        return const TableViewCell(child: SizedBox.shrink());
      }
      // A merged block: every vicinity in it returns the anchor's cell.
      final block = layout.blockAt(r, c);
      final ar = block?.row ?? r;
      final ac = block?.column ?? c;
      final row = rows[ar];
      final column = columns[ac];
      final content = widget.cells[(row.id, column.id)];
      final longPress = widget.onCellLongPress;
      final child = GridCellBox(
        key: GridTable.cellKey(row.id, column.id),
        cell: content,
        type: column.type,
        tag: grid.tag(content?.tagId),
        background: _todayTint(
          context,
          row,
          column,
          GridLook.cellBackground(
            context,
            style,
            rowIndex: ar,
            cell: content,
            row: row,
            column: column,
          ),
        ),
        look: GridTextLook.of(row, column),
        semanticLabel: (text) =>
            l10n.gridCellLabel(row.label, column.label, text),
        onTap: () => widget.onCellTap(row, column),
        onLongPress: longPress == null ? null : () => longPress(row, column),
      );
      if (block == null) return TableViewCell(child: child);
      return TableViewCell(
        rowMergeStart: block.row + 1,
        rowMergeSpan: block.rowSpan,
        columnMergeStart: block.column + 1,
        columnMergeSpan: block.columnSpan,
        child: child,
      );
    }

    // The stored size arrived: stop showing the dragged one.
    final r = _resizing;
    if (r != null) {
      final line = [...rows, ...columns].where((l) => l.id == r.lineId);
      if (line.isEmpty || line.first.size == r.size) _resizing = null;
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
          _ => m.cellHeight * _sizeOf(rows[i - 1]),
        }),
        columnBuilder: (i) => span(switch (i) {
          0 => m.headerWidth,
          _ when i == columns.length + 1 => AppSizes.minTapTarget,
          _ => m.cellWidth * _sizeOf(columns[i - 1]),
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

/// Grid lines with an accent bar on the inner edge of today's header.
Border _todayEdge(BuildContext context, bool isColumn) {
  final side = BorderSide(color: context.colorScheme.outlineVariant);
  final accent = BorderSide(
    color: context.colors.tables,
    width: AppSizes.selectedBorder * 2,
  );
  return isColumn
      ? Border(right: side, bottom: accent)
      : Border(right: accent, bottom: side);
}

/// Top-left corner of a table.
class GridCorner extends StatelessWidget {
  const new({this.style = const GridStyle(), super.key});

  final GridStyle style;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: GridLook.headerBackground(context, style),
      border: _gridLines(context),
    ),
  );
}

/// A row or column header; [onTap] gets the tap position (for a menu).
/// With [onResize] its outer edge (right for columns, bottom for rows) can
/// be dragged; with [drag] a long press picks it up, and [onDrop] takes
/// another header of the same axis.
class GridHeaderBox extends StatefulWidget {
  const new({
    required this.label,
    this.style = const GridStyle(),
    this.axis = GridAxis.column,
    this.onTap,
    this.onResize,
    this.onResizeEnd,
    this.resizeKey,
    this.drag,
    this.onDrop,
    this.highlighted = false,
    super.key,
  });

  /// Today's line: an accent bar on its inner edge and "Bugün" read out.
  final bool highlighted;

  static const ValueKey<String> todayMarkKey = ValueKey('grid.header.today');
  final String label;
  final GridStyle style;
  final GridAxis axis;
  final ValueChanged<Offset>? onTap;
  final ValueChanged<double>? onResize;
  final VoidCallback? onResizeEnd;
  final Key? resizeKey;
  final GridLineDrag? drag;
  final ValueChanged<GridLineDrag>? onDrop;

  @override
  State<GridHeaderBox> createState() => _GridHeaderBoxState();
}

class _GridHeaderBoxState extends State<GridHeaderBox> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tap = widget.onTap;
    final foreground = GridLook.headerForeground(context, widget.style);
    final background = GridLook.headerBackground(context, widget.style);
    final isColumn = widget.axis == GridAxis.column;

    Widget label({bool elevated = false}) => Material(
      color: background,
      elevation: elevated ? AppSpacing.xs : 0,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.xs),
        child: Center(
          child: Text(
            widget.label,
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: context.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w600,
              color: foreground,
            ),
          ),
        ),
      ),
    );

    Widget box = Material(
      color: _hovered
          ? Color.lerp(background, foreground, AppOpacity.tint)
          : background,
      child: Semantics(
        button: tap != null,
        label: [
          if (tap == null) widget.label else l10n.gridHeaderLabel(widget.label),
          if (widget.highlighted) l10n.gridTodayLine,
        ].join(', '),
        excludeSemantics: true,
        child: InkWell(
          onTapUp: tap == null ? null : (d) => tap(d.globalPosition),
          onTap: tap == null ? null : () {},
          child: DecoratedBox(
            key: widget.highlighted ? GridHeaderBox.todayMarkKey : null,
            decoration: BoxDecoration(
              border: widget.highlighted
                  ? _todayEdge(context, isColumn)
                  : _gridLines(context),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.xs),
              child: Center(
                child: Text(
                  widget.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: foreground,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    final drag = widget.drag;
    if (drag != null) {
      final plain = box;
      box = LayoutBuilder(
        builder: (context, constraints) => LongPressDraggable<GridLineDrag>(
          data: drag,
          axis: isColumn ? Axis.horizontal : Axis.vertical,
          feedback: SizedBox(
            width: constraints.maxWidth,
            height: constraints.maxHeight,
            child: Opacity(
              opacity: AppOpacity.dragging,
              child: label(elevated: true),
            ),
          ),
          childWhenDragging: Opacity(
            opacity: AppOpacity.dragging,
            child: plain,
          ),
          child: plain,
        ),
      );
    }

    final drop = widget.onDrop;
    if (drop != null && drag != null) {
      final inner = box;
      box = DragTarget<GridLineDrag>(
        onWillAcceptWithDetails: (d) =>
            d.data.axis == drag.axis && d.data.lineId != drag.lineId,
        onAcceptWithDetails: (d) => drop(d.data),
        builder: (context, candidates, _) => DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: candidates.isEmpty
                ? null
                : Border.all(
                    color: context.colors.tables,
                    width: AppSizes.selectedBorder,
                  ),
          ),
          child: inner,
        ),
      );
    }

    final resize = widget.onResize;
    if (resize == null) return box;
    return MouseRegion(
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: Stack(
        children: [
          Positioned.fill(child: box),
          PositionedDirectional(
            // Columns: the full-height right edge; rows: the bottom edge.
            top: isColumn ? 0 : null,
            bottom: 0,
            end: 0,
            start: isColumn ? null : 0,
            width: isColumn ? AppSizes.gridResizeHandle : null,
            height: isColumn ? null : AppSizes.gridResizeHandle,
            child: MouseRegion(
              cursor: isColumn
                  ? SystemMouseCursors.resizeColumn
                  : SystemMouseCursors.resizeRow,
              child: GestureDetector(
                key: widget.resizeKey,
                behavior: HitTestBehavior.opaque,
                onHorizontalDragUpdate: isColumn
                    ? (d) => resize(d.primaryDelta ?? 0)
                    : null,
                onHorizontalDragEnd: isColumn
                    ? (_) => widget.onResizeEnd?.call()
                    : null,
                onVerticalDragUpdate: isColumn
                    ? null
                    : (d) => resize(d.primaryDelta ?? 0),
                onVerticalDragEnd: isColumn
                    ? null
                    : (_) => widget.onResizeEnd?.call(),
              ),
            ),
          ),
        ],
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
    this.background,
    this.look = GridTextLook.plain,
    this.onTap,
    this.onLongPress,
    this.semanticLabel,
    super.key,
  });

  final GridCell? cell;

  /// Background from the table look; default: the cell's color.
  final Color? background;

  /// Text weight, alignment and size from the cell's row and column.
  final GridTextLook look;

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
    final small = look.style(context, onSurface);
    final title = [
      ?c?.emoji,
      if (c?.text case final t? when t.isNotEmpty) t,
    ].join(' ');
    final date = c?.date;
    final t = tag;

    final content = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: look.crossAxis,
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
              textAlign: look.textAlign,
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
          background ??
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
                  child: Align(alignment: look.alignment, child: content),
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
