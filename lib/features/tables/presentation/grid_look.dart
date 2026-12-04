import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_labels.dart';
import 'package:material_ui/material_ui.dart';

/// How a cell's text looks: from its row and column.
@immutable
class GridTextLook {
  const new({required this.bold, required this.align, required this.size});

  /// Bold when the row or the column is; the column's alignment and size
  /// win over the row's when set.
  factory of(GridLine row, GridLine column) => GridTextLook(
    bold: row.bold || column.bold,
    align: column.align != GridAlign.center ? column.align : row.align,
    size: column.textSize != GridTextSize.normal
        ? column.textSize
        : row.textSize,
  );

  static const GridTextLook plain = GridTextLook(
    bold: false,
    align: GridAlign.center,
    size: GridTextSize.normal,
  );

  final bool bold;
  final GridAlign align;
  final GridTextSize size;

  TextAlign get textAlign => switch (align) {
    GridAlign.start => TextAlign.start,
    GridAlign.center => TextAlign.center,
    GridAlign.end => TextAlign.end,
  };

  AlignmentDirectional get alignment => switch (align) {
    GridAlign.start => AlignmentDirectional.centerStart,
    GridAlign.center => AlignmentDirectional.center,
    GridAlign.end => AlignmentDirectional.centerEnd,
  };

  CrossAxisAlignment get crossAxis => switch (align) {
    GridAlign.start => CrossAxisAlignment.start,
    GridAlign.center => CrossAxisAlignment.center,
    GridAlign.end => CrossAxisAlignment.end,
  };

  TextStyle? style(BuildContext context, Color color) {
    final theme = context.textTheme;
    final base = switch (size) {
      GridTextSize.small => theme.labelSmall,
      GridTextSize.normal => theme.bodySmall,
      GridTextSize.large => theme.bodyLarge,
    };
    return base?.copyWith(
      color: color,
      fontWeight: bold ? FontWeight.w700 : null,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GridTextLook &&
      other.bold == bold &&
      other.align == align &&
      other.size == size;

  @override
  int get hashCode => Object.hash(bold, align, size);
}

/// Colors of a table from its [GridStyle], its lines and the app style.
abstract final class GridLook {
  /// Header background.
  static Color headerBackground(BuildContext context, GridStyle style) {
    final scheme = context.colorScheme;
    if (style.headerColor case final color?) {
      return (color as GridCellColor?).background(
        context,
        scheme.surfaceContainerHigh,
      );
    }
    return switch (style.theme) {
      GridTheme.plain || GridTheme.banded => scheme.surfaceContainerHigh,
      GridTheme.accent || GridTheme.colorful => context.colors.tables,
    };
  }

  /// Header text: readable on [headerBackground].
  static Color headerForeground(BuildContext context, GridStyle style) {
    final strong =
        style.headerColor == null &&
        (style.theme == GridTheme.accent || style.theme == GridTheme.colorful);
    if (!strong) {
      return style.headerColor == null
          ? context.colors.tables
          : context.colorScheme.onSurface;
    }
    // The lighter of surface / onSurface on a dark accent, else the darker.
    final scheme = context.colorScheme;
    final background = headerBackground(context, style);
    final lightText =
        ThemeData.estimateBrightnessForColor(background) == Brightness.dark;
    final surfaceIsLight =
        ThemeData.estimateBrightnessForColor(scheme.surface) ==
        Brightness.light;
    return lightText == surfaceIsLight ? scheme.surface : scheme.onSurface;
  }

  /// A cell's background: its own color, else its row's, else its
  /// column's, else the theme's band.
  static Color cellBackground(
    BuildContext context,
    GridStyle style, {
    required int rowIndex,
    GridCell? cell,
    GridLine? row,
    GridLine? column,
  }) {
    final surface = context.colorScheme.surface;
    final own = cell?.color ?? row?.color ?? column?.color;
    if (own != null) {
      return (own as GridCellColor?).background(context, surface);
    }
    final band = rowIndex.isOdd;
    return switch (style.theme) {
      GridTheme.plain || GridTheme.accent => surface,
      GridTheme.banded =>
        band ? context.colorScheme.surfaceContainerLow : surface,
      GridTheme.colorful =>
        band
            ? Color.lerp(surface, context.colors.tables, AppOpacity.tint)!
            : surface,
    };
  }
}
