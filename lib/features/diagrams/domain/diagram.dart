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

  /// Mind map: a main idea with branches on both sides.
  mindMap,

  /// Family tree: generations from top to bottom.
  familyTree,

  /// Decision tree: a question, the options and their pros and cons.
  decision,

  /// Organization chart: who works with whom.
  orgChart,

  /// Presentation board: frames shown one by one like slides.
  presentation,

  /// UML class diagram (software group).
  umlClass,

  /// Use case diagram (software group).
  useCase,

  /// Entity-relationship diagram (software group).
  erDiagram;

  /// Templates of the separate "Yazılım" group.
  bool get isSoftware => switch (this) {
    umlClass || useCase || erDiagram => true,
    _ => false,
  };

  /// Whether new branches are placed automatically (`DiagramLayout`).
  bool get isTree => switch (this) {
    mindMap || familyTree || decision || orgChart => true,
    _ => false,
  };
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

  /// A picture (`DiagramNode.image`) with an optional caption.
  image,

  /// UML class / database table: a name, then sections separated by a
  /// line of [DiagramText.separator] (attributes, methods).
  classBox,

  /// Stick figure with its name below (use case actor).
  actor,

  /// Frame: a page of a presentation or a system boundary. Drawn behind
  /// everything, selected by its edge or title; its text is the title.
  frame,
}

/// End of a connection.
enum DiagramHead {
  /// Open arrow.
  arrow,

  /// Hollow triangle: inheritance.
  triangle,

  /// Filled diamond: composition.
  diamond,

  /// Hollow diamond: aggregation.
  openDiamond,
}

/// Text conventions of boxes.
abstract final class DiagramText {
  /// A line holding only this splits a class box into sections.
  static const String separator = '--';

  /// Sections of a class box's [text]: name, then the rest.
  static List<List<String>> sections(String text) {
    final sections = <List<String>>[[]];
    for (final line in text.split('\n')) {
      if (line.trim() == separator) {
        sections.add([]);
      } else {
        sections.last.add(line);
      }
    }
    return sections;
  }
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

    /// Boxes with the same group are selected and moved together.
    String? group,

    /// Stored picture of an [DiagramShape.image] box (a file name of the
    /// image store, like list covers).
    String? image,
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

    /// Kind of the heads shown by [arrowEnd] / [arrowStart].
    @Default(DiagramHead.arrow) DiagramHead headEnd,
    @Default(DiagramHead.arrow) DiagramHead headStart,
    @Default(false) bool dashed,

    /// Small texts at the ends (multiplicities like "1" and "0..*").
    @Default('') String startLabel,
    @Default('') String endLabel,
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

  /// Pictures in one diagram.
  static const int maxImages = 30;

  /// Zoom range of the editor.
  static const double minZoom = 0.25;
  static const double maxZoom = 3;
}
