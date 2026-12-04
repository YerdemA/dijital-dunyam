import 'dart:math' as math;

import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram_geometry.dart';

/// Which side / middle line selected boxes are lined up on.
enum DiagramAlign { left, centerX, right, top, centerY, bottom }

/// Changes to a [DiagramDoc]; each returns a new document (the old one
/// stays for undo). Ids that are not in the document are ignored.
extension DiagramEdits on DiagramDoc {
  /// Adds [node] on top, clamped to the canvas and the size limits.
  DiagramDoc addNode(DiagramNode node) {
    if (nodes.length >= DiagramLimits.maxNodes) {
      throw StateError('A diagram has at most ${DiagramLimits.maxNodes} boxes');
    }
    return copyWith(nodes: [...nodes, _fit(node)]);
  }

  /// Moves [ids] by ([dx], [dy]).
  DiagramDoc moveNodes(Set<String> ids, double dx, double dy) => copyWith(
    nodes: [
      for (final n in nodes)
        if (ids.contains(n.id))
          _fit(n.copyWith(x: n.x + dx, y: n.y + dy))
        else
          n,
    ],
  );

  /// Puts [ids]' top-left corners on the grid.
  DiagramDoc snapNodes(Set<String> ids) => copyWith(
    nodes: [
      for (final n in nodes)
        if (ids.contains(n.id))
          n.copyWith(x: DiagramGeometry.snap(n.x), y: DiagramGeometry.snap(n.y))
        else
          n,
    ],
  );

  /// New size of [id] (top-left corner stays).
  DiagramDoc resizeNode(String id, double width, double height) =>
      _update(id, (n) => _fit(n.copyWith(width: width, height: height)));

  DiagramDoc setText(String id, String text) =>
      _update(id, (n) => n.copyWith(text: _clip(text)));

  DiagramDoc setColor(Set<String> ids, DiagramColor? color) => copyWith(
    nodes: [
      for (final n in nodes)
        if (ids.contains(n.id)) n.copyWith(color: color) else n,
    ],
  );

  DiagramDoc setShape(Set<String> ids, DiagramShape shape) => copyWith(
    nodes: [
      for (final n in nodes)
        if (ids.contains(n.id)) n.copyWith(shape: shape) else n,
    ],
  );

  /// Removes boxes [nodeIds] (with their arrows) and arrows [edgeIds].
  DiagramDoc remove({
    Set<String> nodeIds = const {},
    Set<String> edgeIds = const {},
  }) => copyWith(
    nodes: [
      for (final n in nodes)
        if (!nodeIds.contains(n.id)) n,
    ],
    edges: [
      for (final e in edges)
        if (!edgeIds.contains(e.id) &&
            !nodeIds.contains(e.from) &&
            !nodeIds.contains(e.to))
          e,
    ],
  );

  /// An arrow from [from] to [to]; unchanged for a box to itself, a
  /// missing box or an arrow that already joins them that way.
  DiagramDoc connect(String id, String from, String to) {
    if (from == to || node(from) == null || node(to) == null) return this;
    if (edges.any((e) => e.from == from && e.to == to)) return this;
    if (edges.length >= DiagramLimits.maxEdges) return this;
    return copyWith(
      edges: [
        ...edges,
        DiagramEdge(id: id, from: from, to: to),
      ],
    );
  }

  DiagramDoc updateEdge(String id, DiagramEdge Function(DiagramEdge) change) =>
      copyWith(
        edges: [
          for (final e in edges)
            if (e.id == id) change(e) else e,
        ],
      );

  DiagramDoc setEdgeLabel(String id, String label) =>
      updateEdge(id, (e) => e.copyWith(label: _clip(label)));

  /// Puts [ids] on top (front) or bottom (back), keeping their order.
  DiagramDoc reorder(Set<String> ids, {required bool front}) {
    final picked = [
      for (final n in nodes)
        if (ids.contains(n.id)) n,
    ];
    final rest = [
      for (final n in nodes)
        if (!ids.contains(n.id)) n,
    ];
    return copyWith(nodes: front ? [...rest, ...picked] : [...picked, ...rest]);
  }

  /// Lines [ids] up on the [align] side of the box around them.
  DiagramDoc align(Set<String> ids, DiagramAlign align) {
    final picked = [
      for (final n in nodes)
        if (ids.contains(n.id)) n,
    ];
    if (picked.length < 2) return this;
    final left = picked.map((n) => n.x).reduce(math.min);
    final top = picked.map((n) => n.y).reduce(math.min);
    final right = picked.map((n) => n.right).reduce(math.max);
    final bottom = picked.map((n) => n.bottom).reduce(math.max);
    DiagramNode place(DiagramNode n) => switch (align) {
      DiagramAlign.left => n.copyWith(x: left),
      DiagramAlign.centerX => n.copyWith(x: (left + right - n.width) / 2),
      DiagramAlign.right => n.copyWith(x: right - n.width),
      DiagramAlign.top => n.copyWith(y: top),
      DiagramAlign.centerY => n.copyWith(y: (top + bottom - n.height) / 2),
      DiagramAlign.bottom => n.copyWith(y: bottom - n.height),
    };
    return copyWith(
      nodes: [
        for (final n in nodes)
          if (ids.contains(n.id)) place(n) else n,
      ],
    );
  }

  /// Spreads [ids] with equal gaps between the first and last box,
  /// [horizontal]ly or vertically.
  DiagramDoc distribute(Set<String> ids, {required bool horizontal}) {
    final picked = [
      for (final n in nodes)
        if (ids.contains(n.id)) n,
    ];
    if (picked.length < 3) return this;
    double start(DiagramNode n) => horizontal ? n.x : n.y;
    double size(DiagramNode n) => horizontal ? n.width : n.height;
    picked.sort((a, b) => start(a).compareTo(start(b)));
    final first = start(picked.first);
    final end = start(picked.last) + size(picked.last);
    final used = picked.fold<double>(0, (s, n) => s + size(n));
    final gap = (end - first - used) / (picked.length - 1);
    final placed = <String, double>{};
    var at = first;
    for (final n in picked) {
      placed[n.id] = at;
      at += size(n) + gap;
    }
    return copyWith(
      nodes: [
        for (final n in nodes)
          if (placed[n.id] case final p?)
            if (horizontal) n.copyWith(x: p) else n.copyWith(y: p)
          else
            n,
      ],
    );
  }

  /// Copies of [ids] (and arrows between them) moved by [offset], on top.
  /// [newId] makes fresh ids; returns the document and the copies' ids.
  (DiagramDoc, Set<String>) duplicate(
    Set<String> ids,
    String Function() newId, {
    double offset = DiagramLimits.grid * 2,
  }) {
    final map = <String, String>{};
    final groups = <String, String>{};
    final copies = <DiagramNode>[];
    for (final n in nodes) {
      if (!ids.contains(n.id)) continue;
      if (nodes.length + copies.length >= DiagramLimits.maxNodes) break;
      final id = newId();
      map[n.id] = id;
      copies.add(
        _fit(
          n.copyWith(
            id: id,
            x: n.x + offset,
            y: n.y + offset,
            group: n.group == null ? null : groups.putIfAbsent(n.group!, newId),
          ),
        ),
      );
    }
    final edgeCopies = [
      for (final e in edges)
        if (map[e.from] case final from?)
          if (map[e.to] case final to?)
            e.copyWith(id: newId(), from: from, to: to),
    ];
    return (
      copyWith(nodes: [...nodes, ...copies], edges: [...edges, ...edgeCopies]),
      map.values.toSet(),
    );
  }

  /// [ids] and every box that shares a group with one of them.
  Set<String> withGroups(Set<String> ids) {
    final groups = {
      for (final n in nodes)
        if (ids.contains(n.id) && n.group != null) n.group,
    };
    if (groups.isEmpty) return ids;
    return {
      ...ids,
      for (final n in nodes)
        if (groups.contains(n.group)) n.id,
    };
  }

  /// Joins [ids] (at least two) into the new group [groupId].
  DiagramDoc group(Set<String> ids, String groupId) {
    if (ids.where((id) => node(id) != null).length < 2) return this;
    return copyWith(
      nodes: [
        for (final n in nodes)
          if (ids.contains(n.id)) n.copyWith(group: groupId) else n,
      ],
    );
  }

  /// Takes [ids] out of their groups.
  DiagramDoc ungroup(Set<String> ids) => copyWith(
    nodes: [
      for (final n in nodes)
        if (ids.contains(n.id)) n.copyWith(group: null) else n,
    ],
  );

  /// The box an arrow comes from into [id] (its branch parent), if any.
  String? parentOf(String id) {
    for (final e in edges) {
      if (e.to == id) return e.from;
    }
    return null;
  }

  /// A new box [childId] joined to [parentId] by arrow [edgeId]: a branch.
  /// It takes the parent's size and shape (a plain box for questions,
  /// texts and pictures), the style of the parent's arrows and sits to the
  /// right of the parent, below its other branches. Unchanged at the box
  /// limit or for a missing parent.
  DiagramDoc addChild(String parentId, String childId, String edgeId) {
    final parent = node(parentId);
    if (parent == null || nodes.length >= DiagramLimits.maxNodes) return this;
    DiagramEdge? model;
    for (final e in edges) {
      if (e.from == parentId || e.to == parentId) {
        model = e;
        if (e.from == parentId) break;
      }
    }
    var y = parent.y;
    for (final e in edges) {
      if (e.from != parentId) continue;
      final c = node(e.to);
      if (c != null && c.bottom + DiagramLimits.grid * 2 > y) {
        y = c.bottom + DiagramLimits.grid * 2;
      }
    }
    final shape = switch (parent.shape) {
      DiagramShape.diamond ||
      DiagramShape.text ||
      DiagramShape.image ||
      DiagramShape.actor ||
      DiagramShape.frame => DiagramShape.rounded,
      final s => s,
    };
    final child = DiagramNode(
      id: childId,
      shape: shape,
      x: parent.right + DiagramLimits.grid * 5,
      y: y,
      width: switch (parent.shape) {
        DiagramShape.image ||
        DiagramShape.actor ||
        DiagramShape.frame => DiagramLimits.nodeWidth,
        _ => parent.width,
      },
      height: switch (parent.shape) {
        DiagramShape.diamond ||
        DiagramShape.image ||
        DiagramShape.actor ||
        DiagramShape.frame => DiagramLimits.nodeHeight,
        _ => parent.height,
      },
    );
    return addNode(child).copyWith(
      edges: [
        ...edges,
        DiagramEdge(
          id: edgeId,
          from: parentId,
          to: childId,
          lineStyle: model?.lineStyle ?? DiagramLineStyle.straight,
          arrowEnd: model?.arrowEnd ?? true,
          arrowStart: model?.arrowStart ?? false,
        ),
      ],
    );
  }

  DiagramDoc _update(String id, DiagramNode Function(DiagramNode) change) =>
      copyWith(
        nodes: [
          for (final n in nodes)
            if (n.id == id) change(n) else n,
        ],
      );

  static String _clip(String text) => text.length <= DiagramLimits.maxText
      ? text
      : text.substring(0, DiagramLimits.maxText);

  static DiagramNode _fit(DiagramNode n) {
    const e = DiagramLimits.extent;
    final w = n.width.clamp(DiagramLimits.minSide, DiagramLimits.maxSide);
    final h = n.height.clamp(DiagramLimits.minSide, DiagramLimits.maxSide);
    return n.copyWith(
      width: w,
      height: h,
      x: n.x.clamp(-e, e - w),
      y: n.y.clamp(-e, e - h),
      text: _clip(n.text),
    );
  }
}

/// Undo / redo of a diagram being edited.
class DiagramHistory {
  new(this._current);

  /// Steps kept for undo.
  static const int limit = 100;

  DiagramDoc _current;
  final List<DiagramDoc> _past = [];
  final List<DiagramDoc> _future = [];

  DiagramDoc get current => _current;
  bool get canUndo => _past.isNotEmpty;
  bool get canRedo => _future.isNotEmpty;

  /// Makes [doc] current; an unchanged document adds no step.
  void push(DiagramDoc doc) {
    if (doc == _current) return;
    _past.add(_current);
    if (_past.length > limit) _past.removeAt(0);
    _future.clear();
    _current = doc;
  }

  /// Replaces the current document without a step (live dragging; the
  /// drag start was pushed already).
  // A method, not a setter: it reads as an action next to push / undo.
  // ignore: use_setters_to_change_properties
  void replace(DiagramDoc doc) => _current = doc;

  void undo() {
    if (!canUndo) return;
    _future.add(_current);
    _current = _past.removeLast();
  }

  void redo() {
    if (!canRedo) return;
    _past.add(_current);
    _current = _future.removeLast();
  }
}
