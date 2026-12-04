import 'dart:convert';

import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';

/// [DiagramDoc] as stored in `diagrams.document`:
/// `{"v":1,"nodes":[...],"edges":[...]}`. Defaults are left out; unknown
/// shapes / colors fall back, broken entries and arrows to missing boxes
/// are dropped, so a document from a newer app still opens.
abstract final class DiagramCodec {
  static const int version = 1;

  static String encode(DiagramDoc doc) => jsonEncode({
    'v': version,
    'nodes': [
      for (final n in doc.nodes)
        {
          'id': n.id,
          'shape': n.shape.name,
          'x': _num(n.x),
          'y': _num(n.y),
          'w': _num(n.width),
          'h': _num(n.height),
          if (n.text.isNotEmpty) 'text': n.text,
          if (n.color case final c?) 'color': c.name,
          'g': ?n.group,
          'img': ?n.image,
        },
    ],
    'edges': [
      for (final e in doc.edges)
        {
          'id': e.id,
          'from': e.from,
          'to': e.to,
          if (e.label.isNotEmpty) 'label': e.label,
          if (e.lineStyle != DiagramLineStyle.straight)
            'line': e.lineStyle.name,
          if (!e.arrowEnd) 'arrowEnd': false,
          if (e.arrowStart) 'arrowStart': true,
          if (e.headEnd != DiagramHead.arrow) 'headEnd': e.headEnd.name,
          if (e.headStart != DiagramHead.arrow) 'headStart': e.headStart.name,
          if (e.dashed) 'dashed': true,
          if (e.startLabel.isNotEmpty) 'startLabel': e.startLabel,
          if (e.endLabel.isNotEmpty) 'endLabel': e.endLabel,
        },
    ],
  });

  static DiagramDoc decode(String json) {
    final Object? root;
    try {
      root = jsonDecode(json);
    } on FormatException {
      return const DiagramDoc();
    }
    if (root is! Map<String, dynamic>) return const DiagramDoc();
    final shapes = DiagramShape.values.asNameMap();
    final colors = DiagramColor.values.asNameMap();
    final nodes = <DiagramNode>[];
    final ids = <String>{};
    for (final raw in _list(root['nodes'])) {
      final id = raw['id'];
      final x = raw['x'];
      final y = raw['y'];
      final w = raw['w'];
      final h = raw['h'];
      if (id is! String || x is! num || y is! num || w is! num || h is! num) {
        continue;
      }
      if (!ids.add(id)) continue;
      nodes.add(
        DiagramNode(
          id: id,
          shape: shapes[raw['shape']] ?? DiagramShape.rectangle,
          x: x.toDouble(),
          y: y.toDouble(),
          width: w.toDouble(),
          height: h.toDouble(),
          text: raw['text'] is String ? raw['text'] as String : '',
          color: colors[raw['color']],
          group: raw['g'] is String ? raw['g'] as String : null,
          image: raw['img'] is String ? raw['img'] as String : null,
        ),
      );
    }
    final edges = <DiagramEdge>[];
    final edgeIds = <String>{};
    final heads = DiagramHead.values.asNameMap();
    for (final raw in _list(root['edges'])) {
      final id = raw['id'];
      final from = raw['from'];
      final to = raw['to'];
      if (id is! String || from is! String || to is! String) continue;
      if (!ids.contains(from) || !ids.contains(to) || from == to) continue;
      if (!edgeIds.add(id)) continue;
      edges.add(
        DiagramEdge(
          id: id,
          from: from,
          to: to,
          label: raw['label'] is String ? raw['label'] as String : '',
          lineStyle:
              DiagramLineStyle.values.asNameMap()[raw['line']] ??
              DiagramLineStyle.straight,
          arrowEnd: raw['arrowEnd'] != false,
          arrowStart: raw['arrowStart'] == true,
          headEnd: heads[raw['headEnd']] ?? DiagramHead.arrow,
          headStart: heads[raw['headStart']] ?? DiagramHead.arrow,
          dashed: raw['dashed'] == true,
          startLabel: raw['startLabel'] is String
              ? raw['startLabel'] as String
              : '',
          endLabel: raw['endLabel'] is String ? raw['endLabel'] as String : '',
        ),
      );
    }
    return DiagramDoc(nodes: nodes, edges: edges);
  }

  /// Picture files a stored document refers to (sync and backups).
  static Set<String> imageFiles(String json) => {
    for (final n in decode(json).nodes) ?n.image,
  };

  /// Whole numbers without ".0" (smaller JSON).
  static num _num(double v) => v == v.roundToDouble() ? v.round() : v;

  static Iterable<Map<String, dynamic>> _list(Object? value) => value is List
      ? value.whereType<Map<String, dynamic>>()
      : const <Map<String, dynamic>>[];
}
