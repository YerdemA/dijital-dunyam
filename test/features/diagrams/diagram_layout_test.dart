import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/features/diagrams/data/diagram_codec.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram_edits.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram_geometry.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram_layout.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/diagram_labels.dart';
import 'package:flutter_test/flutter_test.dart';

DiagramNode box(String id, {double x = 0, double y = 0, double w = 100}) =>
    DiagramNode(
      id: id,
      shape: DiagramShape.rounded,
      x: x,
      y: y,
      width: w,
      height: 50,
    );

DiagramEdge link(String from, String to) =>
    DiagramEdge(id: '$from-$to', from: from, to: to);

void main() {
  // r → a, b; a → a1, a2. Everything starts piled up at the origin.
  final tree = DiagramDoc(
    nodes: [
      box('r', x: 1000, y: 500),
      box('a'),
      box('b'),
      box('a1'),
      box('a2'),
      box('loose', x: 7, y: 7),
    ],
    edges: [link('r', 'a'), link('r', 'b'), link('a', 'a1'), link('a', 'a2')],
  );

  bool overlaps(DiagramDoc doc) {
    final rects = [
      for (final n in doc.nodes)
        if (n.id != 'loose') DiagramGeometry.rectOf(n),
    ];
    for (var i = 0; i < rects.length; i++) {
      for (var j = i + 1; j < rects.length; j++) {
        if (rects[i].overlaps(rects[j])) return true;
      }
    }
    return false;
  }

  group('layout', () {
    test('down: root stays, children below, centred, no overlaps', () {
      final d = DiagramLayout.arrange(tree, DiagramLayoutStyle.down);
      final r = d.node('r')!;
      expect((r.x, r.y), (1000.0, 500.0));
      final a = d.node('a')!;
      final b = d.node('b')!;
      expect(a.y, r.bottom + DiagramLayout.levelGap);
      expect(b.y, a.y);
      expect(a.x, lessThan(b.x));
      expect(d.node('a1')!.y, a.bottom + DiagramLayout.levelGap);
      // The parent sits over the middle of its children.
      final a1 = d.node('a1')!;
      final a2 = d.node('a2')!;
      expect(a.centerX, closeTo((a1.centerX + a2.centerX) / 2, 1));
      expect(d.node('loose'), tree.node('loose'));
      expect(overlaps(d), isFalse);
    });

    test('right: children to the right', () {
      final d = DiagramLayout.arrange(tree, DiagramLayoutStyle.right);
      final r = d.node('r')!;
      expect(d.node('a')!.x, r.right + DiagramLayout.levelGap);
      expect(d.node('a1')!.x, d.node('a')!.right + DiagramLayout.levelGap);
      expect(overlaps(d), isFalse);
    });

    test('mind map: branches on both sides', () {
      final d = DiagramLayout.arrange(tree, DiagramLayoutStyle.mindMap);
      final r = d.node('r')!;
      final a = d.node('a')!;
      final b = d.node('b')!;
      expect(a.x, r.right + DiagramLayout.levelGap);
      expect(b.right, r.x - DiagramLayout.levelGap);
      expect(d.node('a1')!.x, greaterThan(a.right));
      expect(overlaps(d), isFalse);
    });

    test('around one box: only its tree; loops and two parents are safe', () {
      final doc = tree.copyWith(
        nodes: [...tree.nodes, box('x', x: 3000), box('y', x: 3000)],
        edges: [
          ...tree.edges,
          link('x', 'y'),
          link('a1', 'r'), // loop
          link('b', 'a2'), // second parent
        ],
      );
      final d = DiagramLayout.arrange(
        doc,
        DiagramLayoutStyle.down,
        around: 'a2',
      );
      expect(d.node('x'), doc.node('x'));
      expect(d.node('y'), doc.node('y'));
      expect(d.node('a')!.y, greaterThan(d.node('r')!.y));
      expect(
        DiagramLayout.arrange(const DiagramDoc(), DiagramLayoutStyle.down),
        const DiagramDoc(),
      );
      // A box without arrows: nothing to arrange.
      expect(
        DiagramLayout.arrange(doc, DiagramLayoutStyle.down, around: 'loose'),
        doc,
      );
    });
  });

  group('branches and groups', () {
    test('addChild copies the parent style and stacks below siblings', () {
      final doc = DiagramDoc(nodes: [box('r')]);
      var d = doc.addChild('r', 'c1', 'e1');
      final c1 = d.node('c1')!;
      expect(c1.x, greaterThan(100));
      expect(c1.width, 100);
      expect(d.edges.single.from, 'r');
      d = d.updateEdge(
        'e1',
        (e) => e.copyWith(lineStyle: DiagramLineStyle.elbow, arrowEnd: false),
      );
      d = d.addChild('r', 'c2', 'e2');
      expect(d.node('c2')!.y, greaterThan(c1.bottom));
      expect(d.edge('e2')!.lineStyle, DiagramLineStyle.elbow);
      expect(d.edge('e2')!.arrowEnd, isFalse);
      expect(d.parentOf('c2'), 'r');
      expect(d.parentOf('r'), isNull);
      expect(doc.addChild('gone', 'x', 'y'), doc);
    });

    test('group, select with group, duplicate, ungroup', () {
      final doc = DiagramDoc(nodes: [box('a'), box('b'), box('c')]);
      expect(doc.group({'a'}, 'g'), doc);
      final d = doc.group({'a', 'b'}, 'g');
      expect(d.withGroups({'a'}), {'a', 'b'});
      expect(d.withGroups({'c'}), {'c'});
      var n = 0;
      final (copy, ids) = d.duplicate({'a', 'b'}, () => 'n${n++}');
      final groups = {for (final id in ids) copy.node(id)!.group};
      expect(groups, hasLength(1));
      expect(groups.single, isNot('g'));
      expect(d.ungroup({'a', 'b'}).withGroups({'a'}), {'a'});
    });

    test('codec keeps groups and pictures; lists picture files', () {
      final doc = DiagramDoc(
        nodes: [
          box('a').copyWith(group: 'g'),
          box('p').copyWith(shape: DiagramShape.image, image: 'pic.jpg'),
        ],
      );
      final json = DiagramCodec.encode(doc);
      expect(DiagramCodec.decode(json), doc);
      expect(DiagramCodec.imageFiles(json), {'pic.jpg'});
      expect(DiagramCodec.imageFiles('nope'), isEmpty);
    });
  });

  test('tree templates come arranged without overlaps', () {
    final l10n = AppLocalizationsTr();
    var n = 0;
    for (final kind in DiagramKind.values.where((k) => k.isTree)) {
      final doc = DiagramTemplates.doc(l10n, kind, () => 'id${n++}');
      expect(doc.nodes.length, greaterThan(3), reason: kind.name);
      expect(doc.edges, isNotEmpty, reason: kind.name);
      expect(overlaps(doc), isFalse, reason: kind.name);
    }
  });
}
