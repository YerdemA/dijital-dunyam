import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tables/domain/grid_layout.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_look.dart';
import 'package:dijital_dunyam/features/tables/presentation/widgets/grid_table.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// The whole table (title, headers, every shown cell) laid out at 100 %,
/// without scrolling: what an exported image shows. Same sizes, looks and
/// merged cells as the editor.
class GridSnapshot extends StatelessWidget {
  const new({required this.grid, required this.cells, super.key});

  final Grid grid;
  final Map<(String, String), GridCell> cells;

  @override
  Widget build(BuildContext context) {
    final side = BorderSide(color: context.colorScheme.outlineVariant);
    final layout = GridLayout.of(grid);
    final rows = layout.rows;
    final columns = layout.columns;
    final style = grid.style;
    const hw = AppSizes.gridHeaderWidth;
    const hh = AppSizes.gridHeaderHeight;

    // Line edges: xs[i] is where column i starts (after the row headers).
    final xs = <double>[hw];
    for (final c in columns) {
      xs.add(xs.last + AppSizes.gridCellWidth * c.size);
    }
    final ys = <double>[hh];
    for (final r in rows) {
      ys.add(ys.last + AppSizes.gridCellHeight * r.size);
    }

    Widget at(double x, double y, double w, double h, Widget child) =>
        Positioned(left: x, top: y, width: w, height: h, child: child);

    final children = <Widget>[
      at(0, 0, hw, hh, GridCorner(style: style)),
      for (final (i, c) in columns.indexed)
        at(
          xs[i],
          0,
          xs[i + 1] - xs[i],
          hh,
          GridHeaderBox(label: c.label, style: style),
        ),
      for (final (i, r) in rows.indexed)
        at(
          0,
          ys[i],
          hw,
          ys[i + 1] - ys[i],
          GridHeaderBox(label: r.label, style: style, axis: GridAxis.row),
        ),
      for (final (i, r) in rows.indexed)
        for (final (j, c) in columns.indexed)
          if (!layout.isCovered(i, j))
            if (layout.blockAt(i, j) case final block)
              at(
                xs[j],
                ys[i],
                xs[j + (block?.columnSpan ?? 1)] - xs[j],
                ys[i + (block?.rowSpan ?? 1)] - ys[i],
                GridCellBox(
                  cell: cells[(r.id, c.id)],
                  type: c.type,
                  tag: grid.tag(cells[(r.id, c.id)]?.tagId),
                  background: GridLook.cellBackground(
                    context,
                    style,
                    rowIndex: i,
                    cell: cells[(r.id, c.id)],
                    row: r,
                    column: c,
                  ),
                  look: GridTextLook.of(r, c),
                ),
              ),
    ];

    return MediaQuery(
      // Same image whatever the system text size is.
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: ColoredBox(
        color: context.colorScheme.surface,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: xs.last,
                child: Text(
                  grid.name,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.textTheme.titleMedium,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(left: side, top: side),
                ),
                child: SizedBox(
                  width: xs.last,
                  height: ys.last,
                  child: Stack(children: children),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Image size limits of an export.
abstract final class GridImage {
  /// Sharp on phones and in chats.
  static const double pixelRatio = 3;

  /// Longest side in pixels (keeps 50 × 50 tables within memory).
  static const double maxSide = 6000;

  /// [pixelRatio], lowered so the longest side stays within [maxSide].
  static double ratioFor(Size size) {
    final longest = math.max(size.width, size.height);
    return longest <= 0 ? pixelRatio : math.min(pixelRatio, maxSide / longest);
  }

  /// PNG bytes of the [RepaintBoundary] with [key] (must be painted).
  static Future<Uint8List> capture(GlobalKey key) async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: ratioFor(boundary.size));
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }
}
