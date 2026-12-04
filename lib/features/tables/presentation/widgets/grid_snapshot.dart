import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tables/presentation/widgets/grid_table.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

/// The whole table (title, headers, every cell) laid out at 100 %, without
/// scrolling: what an exported image shows.
class GridSnapshot extends StatelessWidget {
  const new({required this.grid, required this.cells, super.key});

  final Grid grid;
  final Map<(String, String), GridCell> cells;

  @override
  Widget build(BuildContext context) {
    final side = BorderSide(color: context.colorScheme.outlineVariant);
    SizedBox box(double width, double height, Widget child) =>
        SizedBox(width: width, height: height, child: child);
    const w = AppSizes.gridCellWidth;
    const h = AppSizes.gridCellHeight;
    const hw = AppSizes.gridHeaderWidth;
    const hh = AppSizes.gridHeaderHeight;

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
                width: hw + w * grid.columns.length,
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
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        box(hw, hh, const GridCorner()),
                        for (final c in grid.columns)
                          box(w, hh, GridHeaderBox(label: c.label)),
                      ],
                    ),
                    for (final r in grid.rows)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          box(hw, h, GridHeaderBox(label: r.label)),
                          for (final c in grid.columns)
                            box(
                              w,
                              h,
                              GridCellBox(
                                cell: cells[(r.id, c.id)],
                                type: c.type,
                                tag: grid.tag(cells[(r.id, c.id)]?.tagId),
                              ),
                            ),
                        ],
                      ),
                  ],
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
