import 'package:freezed_annotation/freezed_annotation.dart';

part 'diagram.freezed.dart';

/// What a diagram was made from (its icon in the list).
enum DiagramKind {
  /// Empty canvas.
  blank,

  /// Step-by-step plan: boxes in a row joined by arrows.
  steps,

  /// Flow chart: start, a question, two answers.
  flow,

  /// Plan board: sticky notes.
  board,
}

/// Outline of a box.
enum DiagramShape {
  rectangle,
  rounded,
  ellipse,

  /// Rhombus: a question / decision.
  diamond,

  /// Sticky note: tinted square with a folded corner.
  note,

  /// Text only, no outline.
  text,
}

/// Fill of a box; the same hues as notes and table cells.
enum DiagramColor { yellow, orange, red, pink, purple, blue, teal, green }

/// How a connection is drawn.
enum DiagramLineStyle {
  straight,

  /// Right angles only.
  elbow,
}

/// A box on the canvas. [x], [y] is its top-left corner in canvas units
/// (logical pixels at 100 %).
@freezed
abstract class DiagramNode with _$DiagramNode {
  const factory({
    required String id,
    required DiagramShape shape,
    required double x,
    required double y,
    required double width,
    required double height,
    @Default('') String text,
    DiagramColor? color,
  }) = _DiagramNode;

  const new _();

  double get right => x + width;
  double get bottom => y + height;
  double get centerX => x + width / 2;
  double get centerY => y + height / 2;
}

/// An arrow from box [from] to box [to] that follows them when they move.
@freezed
abstract class DiagramEdge with _$DiagramEdge {
  const factory({
    required String id,
    required String from,
    required String to,
    @Default('') String label,
    @Default(DiagramLineStyle.straight) DiagramLineStyle lineStyle,
    @Default(true) bool arrowEnd,
    @Default(false) bool arrowStart,
  }) = _DiagramEdge;
}

/// Boxes (back to front) and connections: what a diagram holds.
@freezed
abstract class DiagramDoc with _$DiagramDoc {
  const factory({
    @Default(<DiagramNode>[]) List<DiagramNode> nodes,
    @Default(<DiagramEdge>[]) List<DiagramEdge> edges,
  }) = _DiagramDoc;

  const new _();

  DiagramNode? node(String id) {
    for (final n in nodes) {
      if (n.id == id) return n;
    }
    return null;
  }

  DiagramEdge? edge(String id) {
    for (final e in edges) {
      if (e.id == id) return e;
    }
    return null;
  }

  bool get isEmpty => nodes.isEmpty;
}

/// A user-made diagram.
@freezed
abstract class Diagram with _$Diagram {
  const factory({
    required String id,
    required String name,
    required DiagramKind kind,
    required DiagramDoc doc,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) = _Diagram;
}

/// Sizes and limits of diagrams (canvas units).
abstract final class DiagramLimits {
  static const int maxName = 100;
  static const int maxText = 500;
  static const int maxNodes = 500;
  static const int maxEdges = 1000;

  /// Grid the boxes snap to.
  static const double grid = 16;

  /// Default box.
  static const double nodeWidth = 160;
  static const double nodeHeight = 80;

  /// Smallest and largest box side.
  static const double minSide = 32;
  static const double maxSide = 2000;

  /// Boxes and arrows stay within ± this many units of the origin.
  static const double extent = 20000;

  /// Zoom range of the editor.
  static const double minZoom = 0.25;
  static const double maxZoom = 3;
}
