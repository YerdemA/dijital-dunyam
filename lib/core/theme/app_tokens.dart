/// Non-color design tokens: spacing, radius, sizes, motion.
///
/// Screens must use these instead of literal numbers.
library;

import 'package:flutter/widgets.dart';

/// 4/8-based spacing scale.
abstract final class AppSpacing {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;
  static const double xxxl = 48;
}

/// Style-independent radius. The sm/md/lg scale depends on the selected
/// style: read it from the theme with `context.shapes` (see `AppShapes`).
abstract final class AppRadius {
  /// Pill / fully rounded.
  static const double full = 999;
}

/// Component sizes.
abstract final class AppSizes {
  /// Minimum interactive target (accessibility).
  static const double minTapTarget = 48;
  static const double iconXs = 16;
  static const double iconSm = 20;
  static const double iconMd = 24;
  static const double iconLg = 32;
  static const double emptyStateIcon = 64;

  /// Backdrop circle behind the empty-state icon.
  static const double emptyStateBackdrop = 120;

  /// Max width for readable centered content (e.g. empty states).
  static const double readableMaxWidth = 420;

  /// Tallest a picture in a note is shown.
  static const double noteImageMaxHeight = 420;

  /// Width of the extended navigation rail.
  static const double railExtendedWidth = 220;

  /// Border widths.
  static const double hairline = 1;
  static const double selectedBorder = 2;

  /// Theme style preview card (Settings → Görünüm).
  static const double previewDot = 10;

  /// Masonry grid: a column is added for every this many logical px.
  static const double noteCardMinWidth = 180;

  /// Max width of single-column content (editors, forms) on wide windows.
  static const double editorMaxWidth = 760;

  /// First-launch introduction: big illustration circle, module badges.
  static const double welcomeBadge = 112;
  static const double welcomeModuleBadge = 56;

  /// Today tab: two columns from this content width on.
  static const double todayTwoColumnMinWidth = 840;

  /// Search bars stop growing here on wide windows.
  static const double searchBarMaxWidth = 560;

  /// Left pane (list of lists) of the two-pane layout on wide windows.
  static const double listPaneWidth = 360;

  /// List cover grid: a card is never narrower than this (fewer columns).
  static const double coverCardMinWidth = 140;

  /// Cover preview width in the item form.
  static const double coverFormWidth = 150;

  /// Library hub: a card is never narrower than this (fewer columns).
  static const double hubCardMinWidth = 300;

  /// Month grid: minimum day cell height (tap target + event dots).
  static const double calendarCellMinHeight = 52;

  /// Month grid: circle behind the day number.
  static const double calendarDayBadge = 32;

  /// Month grid: event marker dot.
  static const double eventDot = 6;

  /// Colored bar at the start of an agenda entry.
  static const double eventColorBar = 4;

  /// Day dropdown of the birthday form.
  static const double dayFieldWidth = 96;

  /// Color swatch in the event form.
  static const double colorSwatch = 36;

  /// Table editor cells at 100 % zoom (scaled by zoom and system text size).
  static const double gridCellWidth = 112;
  static const double gridCellHeight = 56;
  static const double gridHeaderWidth = 80;
  static const double gridHeaderHeight = 48;

  /// Diagram editor (screen pixels, whatever the zoom): selection handles,
  /// how close a tap must be to an arrow, outline and arrow head sizes.
  static const double diagramHandle = 14;
  static const double diagramHitSlop = 8;
  static const double diagramStroke = 1.5;
  static const double diagramArrowHead = 10;

  /// Inner padding of a box's text and corner radius of rounded boxes
  /// (canvas units).
  static const double diagramPadding = 8;
  static const double diagramCorner = 16;

  /// Space around an exported diagram image.
  static const double diagramExportMargin = 32;

  /// Draggable outer edge of a table header (resizes its line).
  static const double gridResizeHandle = 12;

  /// Corner mark of a table cell with a note.
  static const double gridNoteMark = 10;

  /// Table editor zoom range and step.
  static const double gridZoomMin = 0.6;
  static const double gridZoomMax = 2;
  static const double gridZoomStep = 0.2;

  /// Week/day time grid: height of one hour.
  static const double timeGridHour = 52;

  /// Week/day time grid: hour label column on the left.
  static const double timeGridGutter = 52;

  /// Week/day time grid: drag handle at the bottom of an event (resize).
  static const double timeGridResizeHandle = 10;

  /// Week/day time grid: all-day strip grows up to this, then scrolls.
  static const double timeGridAllDayMaxHeight = 96;

  /// Week/day time grid: the "now" line and its dot.
  static const double timeGridNowLine = 2;
  static const double timeGridNowDot = 8;
}

/// Opacities of tinted backgrounds.
abstract final class AppOpacity {
  /// Accent-tinted background (chips, event blocks).
  static const double tint = 0.15;

  /// An item being dragged.
  static const double dragging = 0.6;
}

/// Non-animation durations.
abstract final class AppDurations {
  /// How long an "undo" snackbar stays.
  static const Duration undoWindow = Duration(seconds: 5);

  /// How long the "new version" snackbar stays.
  static const Duration noticeWindow = Duration(seconds: 10);
}

/// Animation durations (CLAUDE.md: 150–300 ms) and curves.
abstract final class AppMotion {
  static const Duration fast = Duration(milliseconds: 150);
  static const Duration normal = Duration(milliseconds: 200);
  static const Duration slow = Duration(milliseconds: 300);
  static const Curve standard = Curves.easeOutCubic;
}
