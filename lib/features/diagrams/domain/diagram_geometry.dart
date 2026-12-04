import 'dart:math' as math;
import 'dart:ui';

import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';

/// Shapes, arrow paths and hit tests in canvas units.
abstract final class DiagramGeometry {
  static Rect rectOf(DiagramNode n) =>
      Rect.fromLTWH(n.x, n.y, n.width, n.height);

  /// Whether [p] is inside the box's outline (ellipse and diamond follow
  /// their curve; the others are rectangles).
  static bool contains(DiagramNode n, Offset p) {
    final r = rectOf(n);
    if (!r.contains(p)) return false;
    if (n.shape == DiagramShape.frame) {
      // Only the title band and the edges: the inside stays free for
      // panning and for the boxes on the frame.
      const band = DiagramLimits.grid * 2;
      const edge = DiagramLimits.grid / 2;
      return p.dy - r.top <= band ||
          p.dx - r.left <= edge ||
          r.right - p.dx <= edge ||
          r.bottom - p.dy <= edge;
    }
    final dx = (p.dx - r.center.dx) / (r.width / 2);
    final dy = (p.dy - r.center.dy) / (r.height / 2);
    return switch (n.shape) {
      DiagramShape.ellipse => dx * dx + dy * dy <= 1,
      DiagramShape.diamond => dx.abs() + dy.abs() <= 1,
      _ => true,
    };
  }

  /// Frames ordered like slides: rows from top to bottom (frames whose
  /// tops are within half a frame of each other share a row), each row
  /// from left to right.
  static List<DiagramNode> frames(DiagramDoc doc) {
    final frames = [
      for (final n in doc.nodes)
        if (n.shape == DiagramShape.frame) n,
    ]..sort((a, b) => a.y.compareTo(b.y));
    final rows = <List<DiagramNode>>[];
    for (final f in frames) {
      if (rows.isNotEmpty &&
          f.y - rows.last.first.y < rows.last.first.height / 2) {
        rows.last.add(f);
      } else {
        rows.add([f]);
      }
    }
    return [for (final row in rows) ...row..sort((a, b) => a.x.compareTo(b.x))];
  }

  /// Boxes lying wholly inside [frame] (they move with it).
  static Set<String> inside(DiagramDoc doc, DiagramNode frame) {
    final r = rectOf(frame);
    return {
      for (final n in doc.nodes)
        if (n.id != frame.id &&
            r.contains(rectOf(n).topLeft) &&
            r.contains(rectOf(n).bottomRight))
          n.id,
    };
  }

  /// The top-most box under [p] (later boxes are drawn on top).
  static DiagramNode? nodeAt(DiagramDoc doc, Offset p) {
    for (final n in doc.nodes.reversed) {
      if (contains(n, p)) return n;
    }
    return null;
  }

  /// Where the line from the box's center toward [toward] leaves its
  /// outline.
  static Offset boundaryPoint(DiagramNode n, Offset toward) {
    final r = rectOf(n);
    final c = r.center;
    final d = toward - c;
    if (d.distanceSquared == 0) return c;
    final a = r.width / 2;
    final b = r.height / 2;
    final double t;
    switch (n.shape) {
      case DiagramShape.ellipse:
        t = 1 / math.sqrt((d.dx * d.dx) / (a * a) + (d.dy * d.dy) / (b * b));
      case DiagramShape.diamond:
        t = 1 / (d.dx.abs() / a + d.dy.abs() / b);
      case DiagramShape.rectangle ||
          DiagramShape.rounded ||
          DiagramShape.note ||
          DiagramShape.text ||
          DiagramShape.image ||
          DiagramShape.classBox ||
          DiagramShape.actor ||
          DiagramShape.frame:
        final tx = d.dx == 0 ? double.infinity : a / d.dx.abs();
        final ty = d.dy == 0 ? double.infinity : b / d.dy.abs();
        t = math.min(tx, ty);
    }
    return c + d * math.min(t, 1);
  }

  /// Corner points of an arrow from [from] to [to]: two for a straight
  /// line, up to four for an elbow line (leaving and entering the boxes
  /// at the middle of a side).
  static List<Offset> path(
    DiagramNode from,
    DiagramNode to,
    DiagramLineStyle style,
  ) {
    final a = rectOf(from);
    final b = rectOf(to);
    if (style == DiagramLineStyle.straight) {
      return [boundaryPoint(from, b.center), boundaryPoint(to, a.center)];
    }
    final dx = b.center.dx - a.center.dx;
    final dy = b.center.dy - a.center.dy;
    // Mostly side by side: leave sideways, else up / down.
    final horizontal = dx.abs() >= dy.abs();
    if (horizontal) {
      final start = Offset(dx >= 0 ? a.right : a.left, a.center.dy);
      final end = Offset(dx >= 0 ? b.left : b.right, b.center.dy);
      if (start.dy == end.dy) return [start, end];
      final midX = (start.dx + end.dx) / 2;
      return [start, Offset(midX, start.dy), Offset(midX, end.dy), end];
    }
    final start = Offset(a.center.dx, dy >= 0 ? a.bottom : a.top);
    final end = Offset(b.center.dx, dy >= 0 ? b.top : b.bottom);
    if (start.dx == end.dx) return [start, end];
    final midY = (start.dy + end.dy) / 2;
    return [start, Offset(start.dx, midY), Offset(end.dx, midY), end];
  }

  /// Arrow path of [e] in [doc]; `null` when a box is missing.
  static List<Offset>? edgePath(DiagramDoc doc, DiagramEdge e) {
    final from = doc.node(e.from);
    final to = doc.node(e.to);
    if (from == null || to == null) return null;
    return path(from, to, e.lineStyle);
  }

  /// Middle of a polyline by length (where its label sits).
  static Offset midpoint(List<Offset> points) {
    var total = 0.0;
    for (var i = 1; i < points.length; i++) {
      total += (points[i] - points[i - 1]).distance;
    }
    var left = total / 2;
    for (var i = 1; i < points.length; i++) {
      final seg = (points[i] - points[i - 1]).distance;
      if (seg >= left && seg > 0) {
        return Offset.lerp(points[i - 1], points[i], left / seg)!;
      }
      left -= seg;
    }
    return points.first;
  }

  /// Distance from [p] to the segment [a]–[b].
  static double distanceToSegment(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final len2 = ab.distanceSquared;
    if (len2 == 0) return (p - a).distance;
    final t = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / len2).clamp(
      0.0,
      1.0,
    );
    return (p - (a + ab * t)).distance;
  }

  /// The top-most arrow within [tolerance] of [p].
  static DiagramEdge? edgeAt(DiagramDoc doc, Offset p, double tolerance) {
    for (final e in doc.edges.reversed) {
      final pts = edgePath(doc, e);
      if (pts == null) continue;
      for (var i = 1; i < pts.length; i++) {
        if (distanceToSegment(p, pts[i - 1], pts[i]) <= tolerance) return e;
      }
    }
    return null;
  }

  /// Box around every box (and arrow corner); `null` for an empty diagram.
  static Rect? bounds(DiagramDoc doc) {
    Rect? all;
    for (final n in doc.nodes) {
      final r = rectOf(n);
      all = all == null ? r : all.expandToInclude(r);
    }
    for (final e in doc.edges) {
      for (final p in edgePath(doc, e) ?? const <Offset>[]) {
        all = all?.expandToInclude(Rect.fromLTWH(p.dx, p.dy, 0, 0));
      }
    }
    return all;
  }

  /// [v] on the nearest grid line.
  static double snap(double v, [double step = DiagramLimits.grid]) =>
      (v / step).roundToDouble() * step;
}
