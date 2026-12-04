import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/features/diagrams/data/diagram_codec.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram_geometry.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/diagram_labels.dart';
import 'package:flutter_test/flutter_test.dart';

DiagramNode frame(String id, double x, double y) => DiagramNode(
  id: id,
  shape: DiagramShape.frame,
  x: x,
  y: y,
  width: 640,
  height: 360,
);

void main() {
  test('frames read like slides: rows top to bottom, left to right', () {
    final doc = DiagramDoc(
      nodes: [
        frame('c', 0, 500),
        frame('b', 700, 20),
        frame('a', 0, 0),
        frame('d', 700, 480),
        const DiagramNode(
          id: 'box',
          shape: DiagramShape.rounded,
          x: 10,
          y: 10,
          width: 50,
          height: 50,
        ),
      ],
    );
    expect(DiagramGeometry.frames(doc).map((f) => f.id), ['a', 'b', 'c', 'd']);
    expect(DiagramGeometry.inside(doc, doc.node('a')!), {'box'});
    expect(DiagramGeometry.inside(doc, doc.node('d')!), isEmpty);
  });

  test('a frame is hit only on its title band and edges', () {
    final f = frame('f', 0, 0);
    expect(DiagramGeometry.contains(f, const Offset(300, 10)), isTrue);
    expect(DiagramGeometry.contains(f, const Offset(2, 200)), isTrue);
    expect(DiagramGeometry.contains(f, const Offset(300, 200)), isFalse);
  });

  test('class box sections', () {
    expect(DiagramText.sections('Kedi\n--\nad\nyaş\n--\nmiyavla()'), [
      ['Kedi'],
      ['ad', 'yaş'],
      ['miyavla()'],
    ]);
    expect(DiagramText.sections('Tek'), [
      ['Tek'],
    ]);
  });

  test('codec keeps heads, dashes and end texts; unknown head falls back', () {
    const doc = DiagramDoc(
      nodes: [
        DiagramNode(
          id: 'a',
          shape: DiagramShape.classBox,
          x: 0,
          y: 0,
          width: 100,
          height: 100,
        ),
        DiagramNode(
          id: 'b',
          shape: DiagramShape.actor,
          x: 200,
          y: 0,
          width: 64,
          height: 112,
        ),
      ],
      edges: [
        DiagramEdge(
          id: 'e',
          from: 'a',
          to: 'b',
          headEnd: DiagramHead.diamond,
          headStart: DiagramHead.triangle,
          arrowStart: true,
          dashed: true,
          startLabel: '1',
          endLabel: '0..*',
        ),
      ],
    );
    expect(DiagramCodec.decode(DiagramCodec.encode(doc)), doc);
    final odd = DiagramCodec.decode(
      '{"nodes":[{"id":"a","x":0,"y":0,"w":1,"h":1},'
      '{"id":"b","x":0,"y":0,"w":1,"h":1}],'
      '"edges":[{"id":"e","from":"a","to":"b","headEnd":"star"}]}',
    );
    expect(odd.edges.single.headEnd, DiagramHead.arrow);
  });

  test('software and presentation templates', () {
    final l10n = AppLocalizationsTr();
    var n = 0;
    String id() => 'id${n++}';
    final uml = DiagramTemplates.doc(l10n, DiagramKind.umlClass, id);
    expect(uml.nodes, hasLength(3));
    expect(DiagramText.sections(uml.nodes.first.text), hasLength(3));
    final useCase = DiagramTemplates.doc(l10n, DiagramKind.useCase, id);
    expect(
      useCase.nodes.map((x) => x.shape),
      containsAll([DiagramShape.frame, DiagramShape.actor]),
    );
    final system = useCase.nodes.firstWhere(
      (x) => x.shape == DiagramShape.frame,
    );
    expect(
      DiagramGeometry.inside(useCase, system),
      hasLength(3),
      reason: 'use cases sit inside the system boundary',
    );
    final er = DiagramTemplates.doc(l10n, DiagramKind.erDiagram, id);
    expect(er.edges.single.endLabel, '0..*');
    final slides = DiagramTemplates.doc(l10n, DiagramKind.presentation, id);
    expect(DiagramGeometry.frames(slides), hasLength(3));
    for (final kind in DiagramKind.values) {
      expect(kind.label(l10n), isNotEmpty);
      expect(kind.hint(l10n), isNotEmpty);
    }
    for (final shape in DiagramShape.values) {
      expect(shape.label(l10n), isNotEmpty);
    }
  });
}
