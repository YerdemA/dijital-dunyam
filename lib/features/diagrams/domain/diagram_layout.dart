import 'dart:math' as math;

import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';

/// Direction of an automatic tree layout.
enum DiagramLayoutStyle {
  /// Parents above their children (family tree, organization chart).
  down,

  /// Parents left of their children (steps).
  right,

  /// Branches on both sides of the main idea.
  mindMap,
}

/// Places the boxes of a tree (boxes joined by arrows from parent to
/// child) tidily. The root stays where it is; boxes outside the tree do
/// not move. A box with two parents goes under the first one; loops are
/// cut.
abstract final class DiagramLayout {
  /// Between a parent and its children.
  static const double levelGap = DiagramLimits.grid * 5;

  /// Between neighbouring subtrees.
  static const double siblingGap = DiagramLimits.grid * 2;

  /// The layout that suits a diagram made from [kind].
  static DiagramLayoutStyle styleFor(DiagramKind kind) => switch (kind) {
    DiagramKind.mindMap => DiagramLayoutStyle.mindMap,
    DiagramKind.steps => DiagramLayoutStyle.right,
    _ => DiagramLayoutStyle.down,
  };

  /// Arranges the tree that holds [around] or, without it, every tree.
  /// Returns [doc] unchanged when there is nothing to arrange.
  static DiagramDoc arrange(
    DiagramDoc doc,
    DiagramLayoutStyle style, {
    String? around,
  }) {
    final children = <String, List<String>>{};
    final parent = <String, String>{};
    for (final e in doc.edges) {
      (children[e.from] ??= []).add(e.to);
      parent.putIfAbsent(e.to, () => e.from);
    }
    final List<String> roots;
    if (around != null) {
      if (doc.node(around) == null) return doc;
      var root = around;
      final seen = {root};
      for (var p = parent[root]; p != null && seen.add(p); p = parent[p]) {
        root = p;
      }
      roots = [root];
    } else {
      roots = [
        for (final n in doc.nodes)
          if (!parent.containsKey(n.id) && children.containsKey(n.id)) n.id,
      ];
    }
    final placed = <String, (double, double)>{};
    final seen = <String>{};
    for (final root in roots) {
      if (seen.contains(root)) continue;
      _Tree(doc, children, seen, placed).arrange(root, style);
    }
    if (placed.isEmpty) return doc;
    const e = DiagramLimits.extent;
    return doc.copyWith(
      nodes: [
        for (final n in doc.nodes)
          if (placed[n.id] case (final x, final y))
            n.copyWith(
              x: x.roundToDouble().clamp(-e, e - n.width),
              y: y.roundToDouble().clamp(-e, e - n.height),
            )
          else
            n,
      ],
    );
  }
}

class _Tree {
  new(this.doc, this.children, this.seen, this.placed);

  final DiagramDoc doc;
  final Map<String, List<String>> children;
  final Set<String> seen;
  final Map<String, (double, double)> placed;

  final _kids = <String, List<String>>{};
  final _span = <String, double>{};
  late bool _vertical;

  DiagramNode _n(String id) => doc.node(id)!;
  double _cross(String id) => _vertical ? _n(id).width : _n(id).height;
  double _main(String id) => _vertical ? _n(id).height : _n(id).width;

  /// Tree edges below [root]: each box once, the first parent wins.
  void _build(String root) {
    seen.add(root);
    final queue = [root];
    for (var i = 0; i < queue.length; i++) {
      final id = queue[i];
      for (final c in children[id] ?? const <String>[]) {
        if (seen.add(c)) {
          (_kids[id] ??= []).add(c);
          queue.add(c);
        }
      }
    }
  }

  List<String> _children(String id) => _kids[id] ?? const [];

  double _total(List<String> ids) => ids.isEmpty
      ? 0
      : ids.fold<double>(0, (s, c) => s + span(c)) +
            DiagramLayout.siblingGap * (ids.length - 1);

  /// Width (down) or height (right) the subtree of [id] needs.
  double span(String id) =>
      _span[id] ??= math.max(_cross(id), _total(_children(id)));

  void _set(String id, double cross, double main) =>
      placed[id] = _vertical ? (cross, main) : (main, cross);

  /// Places [id]'s subtree in the band starting at [crossStart]; [edge] is
  /// the side nearest the parent (left / top when [sign] is 1, right when
  /// it is -1).
  void _place(String id, double crossStart, double edge, int sign) {
    final cross = crossStart + (span(id) - _cross(id)) / 2;
    final main = sign > 0 ? edge : edge - _main(id);
    _set(id, cross, main);
    _row(
      _children(id),
      crossStart + span(id) / 2,
      sign > 0
          ? main + _main(id) + DiagramLayout.levelGap
          : main - DiagramLayout.levelGap,
      sign,
    );
  }

  /// Places [ids] side by side, centred on [center].
  void _row(List<String> ids, double center, double edge, int sign) {
    var at = center - _total(ids) / 2;
    for (final c in ids) {
      _place(c, at, edge, sign);
      at += span(c) + DiagramLayout.siblingGap;
    }
  }

  void arrange(String root, DiagramLayoutStyle style) {
    _build(root);
    _vertical = style == DiagramLayoutStyle.down;
    final r = _n(root);
    final kids = _children(root);
    if (kids.isEmpty) return;
    if (style != DiagramLayoutStyle.mindMap) {
      _place(
        root,
        (_vertical ? r.x : r.y) - (span(root) - _cross(root)) / 2,
        _vertical ? r.y : r.x,
        1,
      );
      return;
    }
    // Mind map: biggest branches first, each to the lighter side.
    final right = <String>[];
    final left = <String>[];
    var rightSize = 0.0;
    var leftSize = 0.0;
    for (final c in kids) {
      if (rightSize <= leftSize) {
        right.add(c);
        rightSize += span(c);
      } else {
        left.add(c);
        leftSize += span(c);
      }
    }
    placed[root] = (r.x, r.y);
    _row(right, r.centerY, r.right + DiagramLayout.levelGap, 1);
    _row(left, r.centerY, r.x - DiagramLayout.levelGap, -1);
  }
}
