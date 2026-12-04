import 'dart:typed_data';

import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/widgets/diagram_painter.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/widgets/diagram_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  const palette = DiagramPalette(
    background: Color(0xFFFFFFFF),
    boxFill: Color(0xFFEEEEEE),
    outline: Color(0xFF777777),
    text: TextStyle(fontSize: 14, color: Color(0xFF111111)),
    edge: Color(0xFF444444),
    accent: Color(0xFF5560B0),
    gridLine: Color(0xFFDDDDDD),
    dark: false,
  );

  test('empty diagram has no SVG', () {
    expect(DiagramSvg.encode(const DiagramDoc(), palette), isNull);
  });

  test('shapes, arrows, escaped wrapped text and embedded pictures', () {
    const doc = DiagramDoc(
      nodes: [
        DiagramNode(
          id: 'a',
          shape: DiagramShape.diamond,
          x: 0,
          y: 0,
          width: 400,
          height: 240,
          text: 'Kedi & köpek <birlikte> mi yaşar, ne dersin?',
        ),
        DiagramNode(
          id: 'b',
          shape: DiagramShape.ellipse,
          x: 600,
          y: 0,
          width: 160,
          height: 80,
        ),
        DiagramNode(
          id: 'p',
          shape: DiagramShape.image,
          x: 0,
          y: 300,
          width: 200,
          height: 150,
          text: 'Tatil',
          image: 'pic.png',
        ),
      ],
      edges: [DiagramEdge(id: 'e', from: 'a', to: 'b', label: 'evet')],
    );
    final svg = DiagramSvg.encode(
      doc,
      palette,
      images: {
        'pic.png': Uint8List.fromList([0x89, 0x50, 0x4E, 0x47, 1, 2, 3]),
      },
    )!;
    expect(svg, startsWith('<?xml'));
    expect(svg, contains('<svg'));
    expect(svg, contains('<polygon'));
    expect(svg, contains('<ellipse'));
    expect(svg, contains('<polyline'));
    expect(svg, contains('evet'));
    expect(svg, contains('Kedi &amp;'));
    expect(svg, contains('&lt;birlikte&gt;'));
    expect(svg, isNot(contains('<birlikte>')));
    expect(svg, contains('data:image/png;base64,'));
    expect(svg, contains('Tatil'));
    expect('<tspan'.allMatches(svg).length, greaterThan(3));
    expect(svg.trim(), endsWith('</svg>'));
  });

  test('frames first; class boxes, actors, heads, dashes, end texts', () {
    const doc = DiagramDoc(
      nodes: [
        DiagramNode(
          id: 'c',
          shape: DiagramShape.classBox,
          x: 0,
          y: 0,
          width: 200,
          height: 150,
          text: 'Kedi\n--\nad\n--\nmiyavla()',
        ),
        DiagramNode(
          id: 'a',
          shape: DiagramShape.actor,
          x: 400,
          y: 0,
          width: 64,
          height: 112,
          text: 'Kullanıcı',
        ),
        DiagramNode(
          id: 'f',
          shape: DiagramShape.frame,
          x: -50,
          y: -50,
          width: 600,
          height: 300,
          text: 'Sistem',
        ),
      ],
      edges: [
        DiagramEdge(
          id: 'e',
          from: 'c',
          to: 'a',
          headEnd: DiagramHead.triangle,
          dashed: true,
          startLabel: '1',
          endLabel: '0..*',
        ),
      ],
    );
    final svg = DiagramSvg.encode(doc, palette)!;
    expect(svg.indexOf('Sistem'), lessThan(svg.indexOf('Kedi')));
    expect(svg, contains('font-weight="600"'));
    expect(svg, contains('miyavla()'));
    expect(svg, contains('<circle'));
    expect(svg, contains('Kullanıcı'));
    expect(svg, contains('stroke-dasharray'));
    expect(svg, contains('0..*'));
    expect(svg, contains('fill="#ffffff" stroke='), reason: 'hollow head');
  });
}
