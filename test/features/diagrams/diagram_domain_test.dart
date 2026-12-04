import 'dart:ui';

import 'package:dijital_dunyam/features/diagrams/data/diagram_codec.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram_edits.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram_geometry.dart';
import 'package:flutter_test/flutter_test.dart';

DiagramNode box(
  String id, {
  double x = 0,
  double y = 0,
  double w = 100,
  double h = 50,
  DiagramShape shape = DiagramShape.rectangle,
}) => DiagramNode(id: id, shape: shape, x: x, y: y, width: w, height: h);

void main() {
  group('codec', () {
    test('round trip keeps everything; defaults are left out', () {
      final doc = DiagramDoc(
        nodes: [
          box('a').copyWith(text: 'Başla', color: DiagramColor.teal),
          box('b', x: 200.5, shape: DiagramShape.diamond),
        ],
        edges: const [
          DiagramEdge(
            id: 'e',
            from: 'a',
            to: 'b',
            label: 'evet',
            lineStyle: DiagramLineStyle.elbow,
            arrowStart: true,
          ),
          DiagramEdge(id: 'f', from: 'b', to: 'a', arrowEnd: false),
        ],
      );
      final json = DiagramCodec.encode(doc);
      expect(DiagramCodec.decode(json), doc);
      expect(json, contains('"x":0,'));
      expect(json, isNot(contains('arrowStart":false')));
    });

    test('broken or newer documents still open', () {
      expect(DiagramCodec.decode('not json'), const DiagramDoc());
      expect(DiagramCodec.decode('[]'), const DiagramDoc());
      expect(DiagramCodec.decode('{}'), const DiagramDoc());
      final doc = DiagramCodec.decode('''
        {"v": 9, "nodes": [
          {"id": "a", "shape": "star", "x": 1, "y": 2, "w": 3, "h": 4,
           "color": "gold"},
          {"id": "a", "x": 0, "y": 0, "w": 1, "h": 1},
          {"id": "b", "x": "?"},
          {"id": "c", "x": 0, "y": 0, "w": 1, "h": 1}
        ], "edges": [
          {"id": "e", "from": "a", "to": "c", "line": "curvy"},
          {"id": "f", "from": "a", "to": "gone"},
          {"id": "g", "from": "a", "to": "a"}
        ]}''');
      expect(doc.nodes.map((n) => n.id), ['a', 'c']);
      expect(doc.nodes.first.shape, DiagramShape.rectangle);
      expect(doc.nodes.first.color, isNull);
      expect(doc.edges.single.lineStyle, DiagramLineStyle.straight);
    });
  });

  group('geometry', () {
    test('contains follows the outline', () {
      final ellipse = box('e', w: 100, h: 100, shape: DiagramShape.ellipse);
      expect(DiagramGeometry.contains(ellipse, const Offset(50, 50)), isTrue);
      expect(DiagramGeometry.contains(ellipse, const Offset(3, 3)), isFalse);
      final diamond = box('d', w: 100, h: 100, shape: DiagramShape.diamond);
      expect(DiagramGeometry.contains(diamond, const Offset(10, 10)), isFalse);
      expect(DiagramGeometry.contains(diamond, const Offset(50, 10)), isTrue);
      expect(DiagramGeometry.contains(box('r'), const Offset(3, 3)), isTrue);
    });

    test('the top-most box wins', () {
      final doc = DiagramDoc(nodes: [box('under'), box('over', x: 50)]);
      expect(DiagramGeometry.nodeAt(doc, const Offset(60, 10))?.id, 'over');
      expect(DiagramGeometry.nodeAt(doc, const Offset(10, 10))?.id, 'under');
      expect(DiagramGeometry.nodeAt(doc, const Offset(500, 10)), isNull);
    });

    test('boundary points per shape', () {
      final r = box('r', w: 100, h: 50);
      expect(
        DiagramGeometry.boundaryPoint(r, const Offset(500, 25)),
        const Offset(100, 25),
      );
      final e = box('e', w: 100, h: 100, shape: DiagramShape.ellipse);
      final p = DiagramGeometry.boundaryPoint(e, const Offset(150, 150));
      expect((p - const Offset(50, 50)).distance, closeTo(50, 0.001));
      final d = box('d', w: 100, h: 100, shape: DiagramShape.diamond);
      final q = DiagramGeometry.boundaryPoint(d, const Offset(150, 150));
      expect(q.dx, closeTo(75, 0.001));
      expect(q.dy, closeTo(75, 0.001));
    });

    test('straight and elbow paths', () {
      final a = box('a');
      final b = box('b', x: 300, y: 100);
      final straight = DiagramGeometry.path(a, b, DiagramLineStyle.straight);
      expect(straight, hasLength(2));
      expect(straight.first.dx, 100);
      final elbow = DiagramGeometry.path(a, b, DiagramLineStyle.elbow);
      expect(elbow, [
        const Offset(100, 25),
        const Offset(200, 25),
        const Offset(200, 125),
        const Offset(300, 125),
      ]);
      // Below: leaves from the bottom.
      final c = box('c', y: 300);
      expect(DiagramGeometry.path(a, c, DiagramLineStyle.elbow), [
        const Offset(50, 50),
        const Offset(50, 300),
      ]);
    });

    test('edge hits, midpoint, bounds and snap', () {
      final doc = DiagramDoc(
        nodes: [box('a'), box('b', x: 300)],
        edges: const [DiagramEdge(id: 'e', from: 'a', to: 'b')],
      );
      expect(DiagramGeometry.edgeAt(doc, const Offset(200, 27), 4)?.id, 'e');
      expect(DiagramGeometry.edgeAt(doc, const Offset(200, 40), 4), isNull);
      expect(
        DiagramGeometry.midpoint(const [Offset.zero, Offset(10, 0)]),
        const Offset(5, 0),
      );
      expect(DiagramGeometry.bounds(doc), const Rect.fromLTRB(0, 0, 400, 50));
      expect(DiagramGeometry.bounds(const DiagramDoc()), isNull);
      expect(DiagramGeometry.snap(23), 16);
      expect(DiagramGeometry.snap(25), 32);
    });
  });

  group('edits', () {
    final doc = DiagramDoc(
      nodes: [
        box('a'),
        box('b', x: 200, y: 40, w: 60),
        box('c', x: 500, y: 10),
      ],
      edges: const [
        DiagramEdge(id: 'ab', from: 'a', to: 'b'),
        DiagramEdge(id: 'bc', from: 'b', to: 'c'),
      ],
    );

    test('add, move, resize and clamp', () {
      var d = doc.addNode(box('n', x: 1000000, w: 1));
      final n = d.node('n')!;
      expect(n.width, DiagramLimits.minSide);
      expect(n.right, DiagramLimits.extent);
      d = d.moveNodes({'a', 'b'}, 10, 5);
      expect((d.node('a')!.x, d.node('b')!.y), (10.0, 45.0));
      expect(d.node('c')!.x, 500);
      d = d.resizeNode('a', 1, 9999);
      expect((d.node('a')!.width, d.node('a')!.height), (32.0, 2000.0));
      expect(d.snapNodes({'b'}).node('b')!.x, 208);
    });

    test('remove takes the arrows of removed boxes', () {
      final d = doc.remove(nodeIds: {'b'});
      expect(d.nodes.map((n) => n.id), ['a', 'c']);
      expect(d.edges, isEmpty);
      expect(doc.remove(edgeIds: {'ab'}).edges.single.id, 'bc');
    });

    test('connect skips loops, missing boxes and duplicates', () {
      expect(doc.connect('x', 'a', 'a'), doc);
      expect(doc.connect('x', 'a', 'gone'), doc);
      expect(doc.connect('x', 'a', 'b'), doc);
      expect(doc.connect('x', 'b', 'a').edges, hasLength(3));
    });

    test('text, color, shape, labels and order', () {
      var d = doc.setText('a', 'x' * 600);
      expect(d.node('a')!.text.length, DiagramLimits.maxText);
      d = d.setColor({'a', 'c'}, DiagramColor.pink);
      expect(d.node('c')!.color, DiagramColor.pink);
      d = d.setShape({'b'}, DiagramShape.ellipse);
      expect(d.node('b')!.shape, DiagramShape.ellipse);
      d = d.setEdgeLabel('ab', 'sonra');
      expect(d.edge('ab')!.label, 'sonra');
      expect(d.reorder({'a'}, front: true).nodes.last.id, 'a');
      expect(d.reorder({'c'}, front: false).nodes.first.id, 'c');
    });

    test('align and distribute', () {
      final left = doc.align({'a', 'b', 'c'}, DiagramAlign.left);
      expect(left.nodes.map((n) => n.x), everyElement(0));
      final right = doc.align({'a', 'b'}, DiagramAlign.right);
      expect(right.node('b')!.right, 260);
      expect(right.node('a')!.right, 260);
      final middle = doc.align({'a', 'b'}, DiagramAlign.centerY);
      expect(middle.node('a')!.centerY, middle.node('b')!.centerY);
      expect(doc.align({'a'}, DiagramAlign.left), doc);

      final spread = doc.distribute({'a', 'b', 'c'}, horizontal: true);
      // 600 wide, boxes take 260: gaps of 170.
      expect(spread.node('b')!.x, 270);
      expect(spread.node('c')!.x, 500);
    });

    test('duplicate copies boxes and the arrows between them', () {
      var n = 0;
      final (d, ids) = doc.duplicate({'a', 'b'}, () => 'new${n++}');
      expect(ids, hasLength(2));
      expect(d.nodes, hasLength(5));
      expect(d.edges, hasLength(3));
      final copy = d.edges.last;
      expect(ids, containsAll([copy.from, copy.to]));
      expect(d.node(copy.from)!.x, 32);
    });
  });

  test('history: undo, redo, limit; same document adds no step', () {
    final h = DiagramHistory(const DiagramDoc());
    final one = DiagramDoc(nodes: [box('a')]);
    h
      ..push(one)
      ..push(one);
    expect(h.canUndo, isTrue);
    h.undo();
    expect(h.current, const DiagramDoc());
    expect(h.canUndo, isFalse);
    h.redo();
    expect(h.current, one);
    h
      ..undo()
      ..push(DiagramDoc(nodes: [box('b')]));
    expect(h.canRedo, isFalse);
    for (var i = 0; i < DiagramHistory.limit + 10; i++) {
      h.push(DiagramDoc(nodes: [box('n$i')]));
    }
    var undos = 0;
    while (h.canUndo) {
      h.undo();
      undos++;
    }
    expect(undos, DiagramHistory.limit);
  });
}
