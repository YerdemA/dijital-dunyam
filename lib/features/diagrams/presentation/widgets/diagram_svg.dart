import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram_geometry.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/widgets/diagram_painter.dart';
import 'package:material_ui/material_ui.dart';

/// A diagram as an SVG drawing (vector: sharp at any size, editable in
/// drawing programs). Same look as [DiagramImage]; texts are wrapped with
/// an estimated letter width, pictures are embedded.
abstract final class DiagramSvg {
  /// Average letter width as a share of the font size (for wrapping).
  static const double letterWidth = 0.55;

  /// SVG text of [doc]; `null` for an empty diagram. [images]: picture
  /// bytes by file name (PNG or JPEG).
  static String? encode(
    DiagramDoc doc,
    DiagramPalette palette, {
    Map<String, Uint8List> images = const {},
  }) {
    final bounds = DiagramGeometry.bounds(doc);
    if (bounds == null) return null;
    final area = bounds.inflate(AppSizes.diagramExportMargin);
    final fontSize = palette.text.fontSize ?? 14;
    final font = palette.text.fontFamily ?? 'sans-serif';
    final out = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln(
        '<svg xmlns="http://www.w3.org/2000/svg" '
        'xmlns:xlink="http://www.w3.org/1999/xlink" '
        'width="${_n(area.width)}" height="${_n(area.height)}" '
        'viewBox="${_n(area.left)} ${_n(area.top)} '
        '${_n(area.width)} ${_n(area.height)}" '
        'font-family="${_esc(font)}, sans-serif" '
        'font-size="${_n(fontSize)}">',
      )
      ..writeln(
        '<rect x="${_n(area.left)}" y="${_n(area.top)}" '
        'width="${_n(area.width)}" height="${_n(area.height)}" '
        'fill="${_c(palette.background)}"/>',
      );

    void writeNode(DiagramNode n) {
      final r = DiagramGeometry.rectOf(n);
      final fill = palette.fill(n);
      final fillAttr = fill == null ? 'none' : _c(fill);
      final strokeAttr = n.shape == DiagramShape.text
          ? ''
          : ' stroke="${_c(palette.outline)}" '
                'stroke-width="${_n(AppSizes.diagramStroke)}"';
      final corner = math.min(
        AppSizes.diagramCorner,
        math.min(r.width, r.height) / 2,
      );
      final shape = switch (n.shape) {
        DiagramShape.rectangle ||
        DiagramShape.text ||
        DiagramShape.classBox ||
        DiagramShape.actor ||
        DiagramShape.frame =>
          '<rect x="${_n(r.left)}" y="${_n(r.top)}" width="${_n(r.width)}" '
              'height="${_n(r.height)}"',
        DiagramShape.rounded || DiagramShape.image =>
          '<rect x="${_n(r.left)}" y="${_n(r.top)}" width="${_n(r.width)}" '
              'height="${_n(r.height)}" rx="${_n(corner)}"',
        DiagramShape.ellipse =>
          '<ellipse cx="${_n(r.center.dx)}" cy="${_n(r.center.dy)}" '
              'rx="${_n(r.width / 2)}" ry="${_n(r.height / 2)}"',
        DiagramShape.diamond =>
          '<polygon points="${_n(r.center.dx)},${_n(r.top)} '
              '${_n(r.right)},${_n(r.center.dy)} '
              '${_n(r.center.dx)},${_n(r.bottom)} '
              '${_n(r.left)},${_n(r.center.dy)}"',
        DiagramShape.note => () {
          final fold = math.min(r.width, r.height) * 0.15;
          return '<polygon points="${_n(r.left)},${_n(r.top)} '
              '${_n(r.right - fold)},${_n(r.top)} '
              '${_n(r.right)},${_n(r.top + fold)} '
              '${_n(r.right)},${_n(r.bottom)} '
              '${_n(r.left)},${_n(r.bottom)}"';
        }(),
      };
      if (n.shape == DiagramShape.actor) {
        _actor(out, n, r, fontSize, palette);
        return;
      }
      out.writeln('$shape fill="$fillAttr"$strokeAttr/>');
      final textColor = palette.text.color ?? palette.outline;
      if (n.shape == DiagramShape.frame) {
        if (n.text.isNotEmpty) {
          final lines = _wrap(
            n.text,
            r.width - AppSizes.diagramPadding * 2,
            fontSize,
            1,
          );
          out.writeln(
            '<text x="${_n(r.left + AppSizes.diagramPadding)}" '
            'y="${_n(r.top + AppSizes.diagramPadding / 2 + fontSize)}" '
            'font-weight="600" fill="${_c(textColor)}">'
            '${_esc(lines.first)}</text>',
          );
        }
        return;
      }
      if (n.shape == DiagramShape.classBox) {
        _classBox(out, n, r, fontSize, palette);
        return;
      }

      var textArea = r;
      if (n.shape == DiagramShape.image) {
        final caption = n.text.isEmpty
            ? 0.0
            : math.min(r.height / 2, fontSize * 2 + AppSizes.diagramPadding);
        textArea = Rect.fromLTRB(r.left, r.bottom - caption, r.right, r.bottom);
        final bytes = n.image == null ? null : images[n.image];
        if (bytes != null) {
          final picture = Rect.fromLTRB(
            r.left,
            r.top,
            r.right,
            r.bottom - caption,
          );
          final id = 'clip-${_esc(n.id)}';
          out
            ..writeln(
              '<clipPath id="$id"><rect x="${_n(r.left)}" y="${_n(r.top)}" '
              'width="${_n(r.width)}" height="${_n(r.height)}" '
              'rx="${_n(corner)}"/></clipPath>',
            )
            ..writeln(
              '<image clip-path="url(#$id)" x="${_n(picture.left)}" '
              'y="${_n(picture.top)}" width="${_n(picture.width)}" '
              'height="${_n(picture.height)}" '
              'preserveAspectRatio="xMidYMid slice" '
              'xlink:href="data:${_mime(bytes)};base64,${base64Encode(bytes)}"/>',
            );
        }
      }
      if (n.text.isEmpty) return;
      final inset = switch (n.shape) {
        DiagramShape.diamond => 0.25,
        DiagramShape.ellipse => 0.15,
        _ => 0.0,
      };
      final pad = textArea.deflate(AppSizes.diagramPadding);
      final inner = Rect.fromLTRB(
        pad.left + pad.width * inset,
        pad.top + pad.height * inset,
        pad.right - pad.width * inset,
        pad.bottom - pad.height * inset,
      );
      if (inner.width <= 0 || inner.height <= 0) return;
      final maxLines = math.max(1, (inner.height / (fontSize * 1.3)).floor());
      _text(
        out,
        _wrap(n.text, inner.width, fontSize, maxLines),
        inner.center,
        fontSize,
        palette.text.color ?? palette.outline,
      );
    }

    for (final n in doc.nodes) {
      if (n.shape == DiagramShape.frame) writeNode(n);
    }
    for (final e in doc.edges) {
      final points = DiagramGeometry.edgePath(doc, e);
      if (points == null) continue;
      final stroke = _c(palette.edge);
      final coords = points.map((p) => '${_n(p.dx)},${_n(p.dy)}').join(' ');
      final dash = e.dashed
          ? ' stroke-dasharray="${_n(AppSizes.diagramArrowHead * 0.8)} '
                '${_n(AppSizes.diagramArrowHead * 0.5)}"'
          : '';
      out.writeln(
        '<polyline points="$coords" '
        'fill="none" stroke="$stroke" '
        'stroke-width="${_n(AppSizes.diagramStroke)}" '
        'stroke-linejoin="round"$dash/>',
      );
      final bg = _c(palette.background);
      if (e.arrowEnd) {
        _head(
          out,
          points[points.length - 2],
          points.last,
          e.headEnd,
          stroke,
          bg,
        );
      }
      if (e.arrowStart) {
        _head(out, points[1], points.first, e.headStart, stroke, bg);
      }
      final textColor = palette.text.color ?? palette.edge;
      if (e.startLabel.isNotEmpty) {
        _text(
          out,
          [e.startLabel],
          DiagramPainter.endLabelAt(points[1], points.first),
          fontSize,
          textColor,
        );
      }
      if (e.endLabel.isNotEmpty) {
        _text(
          out,
          [e.endLabel],
          DiagramPainter.endLabelAt(points[points.length - 2], points.last),
          fontSize,
          textColor,
        );
      }
      if (e.label.isNotEmpty) {
        final at = DiagramGeometry.midpoint(points);
        final size = fontSize * 0.85;
        final lines = _wrap(e.label, DiagramLimits.nodeWidth, size, 2);
        final width =
            lines.map((l) => l.length).reduce(math.max) * size * letterWidth +
            AppSizes.diagramPadding;
        final height = lines.length * size * 1.3 + AppSizes.diagramPadding / 2;
        out.writeln(
          '<rect x="${_n(at.dx - width / 2)}" y="${_n(at.dy - height / 2)}" '
          'width="${_n(width)}" height="${_n(height)}" '
          'rx="${_n(AppSizes.diagramPadding)}" '
          'fill="${_c(palette.background)}"/>',
        );
        _text(out, lines, at, size, palette.text.color ?? palette.edge);
      }
    }

    for (final n in doc.nodes) {
      if (n.shape != DiagramShape.frame) writeNode(n);
    }
    out.writeln('</svg>');
    return out.toString();
  }

  static void _actor(
    StringBuffer out,
    DiagramNode n,
    Rect r,
    double fontSize,
    DiagramPalette palette,
  ) {
    final label = n.text.isEmpty ? 0.0 : fontSize * 1.4;
    final f = Rect.fromLTRB(r.left, r.top, r.right, r.bottom - label);
    final cx = f.center.dx;
    final headR = math.min(f.width / 4, f.height / 6);
    final neck = f.top + headR * 2;
    final hip = f.top + f.height * 0.65;
    final arms = f.top + f.height * 0.4;
    final reach = f.width / 2 - AppSizes.diagramStroke;
    final stroke =
        'stroke="${_c(palette.outline)}" '
        'stroke-width="${_n(AppSizes.diagramStroke)}" stroke-linecap="round"';
    String line(Offset a, Offset b) =>
        '<line x1="${_n(a.dx)}" y1="${_n(a.dy)}" x2="${_n(b.dx)}" '
        'y2="${_n(b.dy)}" $stroke/>';
    out
      ..writeln(
        '<circle cx="${_n(cx)}" cy="${_n(f.top + headR)}" r="${_n(headR)}" '
        'fill="none" $stroke/>',
      )
      ..writeln(line(Offset(cx, neck), Offset(cx, hip)))
      ..writeln(line(Offset(cx - reach, arms), Offset(cx + reach, arms)))
      ..writeln(line(Offset(cx, hip), Offset(cx - reach, f.bottom)))
      ..writeln(line(Offset(cx, hip), Offset(cx + reach, f.bottom)));
    if (n.text.isEmpty) return;
    _text(
      out,
      _wrap(n.text, math.max(r.width, DiagramLimits.nodeWidth), fontSize, 1),
      Offset(cx, r.bottom - label / 2),
      fontSize,
      palette.text.color ?? palette.outline,
    );
  }

  static void _classBox(
    StringBuffer out,
    DiagramNode n,
    Rect r,
    double fontSize,
    DiagramPalette palette,
  ) {
    final sections = DiagramText.sections(n.text);
    const pad = AppSizes.diagramPadding;
    final lineH = fontSize * 1.4;
    final nameH = math.min(r.height, lineH + pad);
    final rest = sections.skip(1).toList();
    final lines = rest.fold<int>(0, (s, x) => s + math.max(1, x.length));
    final per = lines == 0 ? 0.0 : (r.height - nameH) / lines;
    final color = _c(palette.text.color ?? palette.outline);
    final name = _wrap(
      sections.first.join(' '),
      r.width - pad * 2,
      fontSize,
      1,
    );
    out.writeln(
      '<text x="${_n(r.center.dx)}" '
      'y="${_n(r.top + nameH / 2 + fontSize * 0.35)}" '
      'text-anchor="middle" font-weight="600" fill="$color">'
      '${_esc(name.first)}</text>',
    );
    var y = r.top + nameH;
    final stroke =
        'stroke="${_c(palette.outline)}" '
        'stroke-width="${_n(AppSizes.diagramStroke)}"';
    for (final section in rest) {
      out.writeln(
        '<line x1="${_n(r.left)}" y1="${_n(y)}" x2="${_n(r.right)}" '
        'y2="${_n(y)}" $stroke/>',
      );
      for (final (i, line) in section.indexed) {
        final text = _wrap(line, r.width - pad * 2, fontSize, 1).first;
        out.writeln(
          '<text x="${_n(r.left + pad)}" '
          'y="${_n(y + i * per + per / 2 + fontSize * 0.35)}" '
          'fill="$color">${_esc(text)}</text>',
        );
      }
      y += math.max(1, section.length) * per;
    }
  }

  static void _text(
    StringBuffer out,
    List<String> lines,
    Offset center,
    double size,
    Color color,
  ) {
    final lineHeight = size * 1.3;
    final top = center.dy - lines.length * lineHeight / 2 + lineHeight * 0.75;
    out.write(
      '<text text-anchor="middle" fill="${_c(color)}" '
      'font-size="${_n(size)}">',
    );
    for (final (i, line) in lines.indexed) {
      out.write(
        '<tspan x="${_n(center.dx)}" y="${_n(top + i * lineHeight)}">'
        '${_esc(line)}</tspan>',
      );
    }
    out.writeln('</text>');
  }

  static void _head(
    StringBuffer out,
    Offset from,
    Offset tip,
    DiagramHead head,
    String color,
    String background,
  ) {
    final points = DiagramPainter.headPoints(from, tip, head);
    if (points.isEmpty) return;
    final hollow =
        head == DiagramHead.triangle || head == DiagramHead.openDiamond;
    final style = hollow
        ? 'fill="$background" stroke="$color" '
              'stroke-width="${_n(AppSizes.diagramStroke)}"'
        : 'fill="$color"';
    final coords = points.map((p) => '${_n(p.dx)},${_n(p.dy)}').join(' ');
    out.writeln('<polygon points="$coords" $style/>');
  }

  /// Words wrapped to [width] (estimated), at most [maxLines] lines, the
  /// last one cut with "…" when text is left over.
  static List<String> _wrap(
    String text,
    double width,
    double size,
    int maxLines,
  ) {
    final perLine = math.max(1, (width / (size * letterWidth)).floor());
    final lines = <String>[];
    for (final paragraph in text.split('\n')) {
      var line = '';
      for (var word in paragraph.split(' ')) {
        while (word.length > perLine) {
          if (line.isNotEmpty) {
            lines.add(line);
            line = '';
          }
          lines.add(word.substring(0, perLine));
          word = word.substring(perLine);
        }
        final next = line.isEmpty ? word : '$line $word';
        if (next.length > perLine) {
          lines.add(line);
          line = word;
        } else {
          line = next;
        }
      }
      lines.add(line);
    }
    if (lines.length <= maxLines) return lines;
    final kept = lines.take(maxLines).toList();
    final last = kept.last;
    kept[maxLines - 1] =
        '${last.length >= perLine ? last.substring(0, perLine - 1) : last}…';
    return kept;
  }

  static String _mime(Uint8List bytes) =>
      bytes.length > 3 && bytes[1] == 0x50 && bytes[2] == 0x4E
      ? 'image/png'
      : 'image/jpeg';

  static String _n(double v) {
    final r = (v * 100).roundToDouble() / 100;
    return r == r.roundToDouble() ? r.round().toString() : r.toString();
  }

  static String _c(Color c) {
    String hex(double v) =>
        (v * 255).round().clamp(0, 255).toRadixString(16).padLeft(2, '0');
    // Theme colors are opaque; transparency is left out.
    return '#${hex(c.r)}${hex(c.g)}${hex(c.b)}';
  }

  static String _esc(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');
}
