import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:dijital_dunyam/core/theme/app_palette.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram_geometry.dart';
import 'package:flutter/foundation.dart' show mapEquals, setEquals;
import 'package:material_ui/material_ui.dart';

/// Theme colors and text style of a diagram, read once per build.
class DiagramPalette {
  const new({
    required this.background,
    required this.boxFill,
    required this.outline,
    required this.text,
    required this.edge,
    required this.accent,
    required this.gridLine,
    required this.dark,
  });

  factory of(BuildContext context) {
    final scheme = context.colorScheme;
    return DiagramPalette(
      background: scheme.surface,
      boxFill: scheme.surfaceContainerHigh,
      outline: scheme.outline,
      text: (context.textTheme.bodyMedium ?? const TextStyle()).copyWith(
        color: scheme.onSurface,
      ),
      edge: scheme.onSurfaceVariant,
      accent: context.colors.diagrams,
      gridLine: scheme.outlineVariant,
      dark: scheme.brightness == Brightness.dark,
    );
  }

  final Color background;
  final Color boxFill;
  final Color outline;
  final TextStyle text;
  final Color edge;
  final Color accent;
  final Color gridLine;
  final bool dark;

  /// Fill of a box: its hue mixed into the background (like note cards);
  /// notes without a color are yellow, text boxes have none.
  Color? fill(DiagramNode n) {
    final color =
        n.color ?? (n.shape == DiagramShape.note ? DiagramColor.yellow : null);
    if (n.shape == DiagramShape.actor) return null;
    if (color == null) {
      return switch (n.shape) {
        DiagramShape.text || DiagramShape.frame => null,
        _ => boxFill,
      };
    }
    if (n.shape == DiagramShape.image) return boxFill;
    return Color.lerp(
      background,
      AppPalette.noteHues[color.name],
      dark ? AppPalette.noteTintDark : AppPalette.noteTintLight,
    );
  }
}

/// Selection handles in canvas units (they keep their screen size).
abstract final class DiagramHandles {
  /// Bottom-right corner: drag to resize.
  static Rect resize(DiagramNode n, double scale) {
    final s = AppSizes.diagramHandle / scale;
    return Rect.fromCenter(
      center: Offset(n.right, n.bottom),
      width: s,
      height: s,
    );
  }

  /// Dot right of the box: drag to another box to connect.
  static Rect connect(DiagramNode n, double scale) {
    final s = AppSizes.diagramHandle / scale;
    return Rect.fromCenter(
      center: Offset(n.right + s * 1.5, n.centerY),
      width: s,
      height: s,
    );
  }

  /// [r] grown to a comfortable touch target.
  static Rect touch(Rect r, double scale) =>
      r.inflate(AppSizes.diagramHitSlop / scale);
}

/// Paints a diagram: grid, arrows, boxes, texts and the selection. The
/// editor and the exported image use the same painter.
class DiagramPainter extends CustomPainter {
  const new({
    required this.doc,
    required this.palette,
    this.scale = 1,
    this.pan = Offset.zero,
    this.selectedNodes = const {},
    this.selectedEdge,
    this.connectFrom,
    this.connectTo,
    this.showGrid = true,
    this.textScaler = TextScaler.noScaling,
    this.images = const {},
  });

  final DiagramDoc doc;
  final DiagramPalette palette;

  /// Screen pixels per canvas unit.
  final double scale;

  /// Where the canvas origin is on screen.
  final Offset pan;
  final Set<String> selectedNodes;
  final String? selectedEdge;

  /// A connection being drawn: from this box to [connectTo] (canvas).
  final String? connectFrom;
  final Offset? connectTo;
  final bool showGrid;
  final TextScaler textScaler;

  /// Loaded pictures by file name; a missing one shows a placeholder.
  final Map<String, ui.Image> images;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(pan.dx, pan.dy)
      ..scale(scale);
    if (showGrid) _paintGrid(canvas, size);
    // Frames are pages: behind arrows and boxes.
    for (final n in doc.nodes) {
      if (n.shape == DiagramShape.frame) _paintNode(canvas, n);
    }
    for (final e in doc.edges) {
      _paintEdge(canvas, e);
    }
    for (final n in doc.nodes) {
      if (n.shape != DiagramShape.frame) _paintNode(canvas, n);
    }
    _paintSelection(canvas);
    canvas.restore();
  }

  void _paintGrid(Canvas canvas, Size size) {
    // Every 4th grid line, only when the lines are far enough apart.
    const step = DiagramLimits.grid * 4;
    if (step * scale < AppSizes.diagramHandle * 2) return;
    final left = -pan.dx / scale;
    final top = -pan.dy / scale;
    final right = left + size.width / scale;
    final bottom = top + size.height / scale;
    final paint = Paint()
      ..color = palette.gridLine.withValues(alpha: AppOpacity.tint * 2)
      ..strokeWidth = 1 / scale;
    for (var x = (left / step).floor() * step; x <= right; x += step) {
      canvas.drawLine(Offset(x, top), Offset(x, bottom), paint);
    }
    for (var y = (top / step).floor() * step; y <= bottom; y += step) {
      canvas.drawLine(Offset(left, y), Offset(right, y), paint);
    }
  }

  Path _outline(DiagramNode n) {
    final r = DiagramGeometry.rectOf(n);
    return switch (n.shape) {
      DiagramShape.rectangle ||
      DiagramShape.text ||
      DiagramShape.classBox ||
      DiagramShape.actor ||
      DiagramShape.frame => Path()..addRect(r),
      DiagramShape.rounded || DiagramShape.image =>
        Path()..addRRect(
          RRect.fromRectAndRadius(
            r,
            Radius.circular(
              math.min(AppSizes.diagramCorner, math.min(r.width, r.height) / 2),
            ),
          ),
        ),
      DiagramShape.ellipse => Path()..addOval(r),
      DiagramShape.diamond =>
        Path()
          ..moveTo(r.center.dx, r.top)
          ..lineTo(r.right, r.center.dy)
          ..lineTo(r.center.dx, r.bottom)
          ..lineTo(r.left, r.center.dy)
          ..close(),
      DiagramShape.note => () {
        final fold = math.min(r.width, r.height) * 0.15;
        return Path()
          ..moveTo(r.left, r.top)
          ..lineTo(r.right - fold, r.top)
          ..lineTo(r.right, r.top + fold)
          ..lineTo(r.right, r.bottom)
          ..lineTo(r.left, r.bottom)
          ..close();
      }(),
    };
  }

  void _paintNode(Canvas canvas, DiagramNode n) {
    final path = _outline(n);
    if (palette.fill(n) case final fill?) {
      canvas.drawPath(path, Paint()..color = fill);
    }
    if (n.shape == DiagramShape.image) _paintImage(canvas, n, path);
    switch (n.shape) {
      case DiagramShape.actor:
        _paintActor(canvas, n);
        return;
      case DiagramShape.frame:
        _paintFrame(canvas, n, path);
        return;
      case DiagramShape.classBox:
        _paintClass(canvas, n, path);
        return;
      case _:
        break;
    }
    if (n.shape != DiagramShape.text) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = palette.outline
          ..strokeWidth = AppSizes.diagramStroke,
      );
    }
    if (n.text.isNotEmpty) _paintText(canvas, n);
  }

  Paint get _outlinePaint => Paint()
    ..style = PaintingStyle.stroke
    ..color = palette.outline
    ..strokeWidth = AppSizes.diagramStroke;

  /// Height of one line of box text.
  double get _lineHeight => textScaler.scale(palette.text.fontSize ?? 14) * 1.4;

  TextPainter _layout(
    String text, {
    double? maxWidth,
    TextAlign align = TextAlign.center,
    int maxLines = 1,
    FontWeight? weight,
  }) => TextPainter(
    text: TextSpan(
      text: text,
      style: weight == null
          ? palette.text
          : palette.text.copyWith(fontWeight: weight),
    ),
    textAlign: align,
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
    maxLines: maxLines,
    ellipsis: '…',
  )..layout(maxWidth: maxWidth ?? double.infinity);

  /// Stick figure; the name is written below it.
  void _paintActor(Canvas canvas, DiagramNode n) {
    final r = DiagramGeometry.rectOf(n);
    final label = n.text.isEmpty ? 0.0 : _lineHeight;
    final figure = Rect.fromLTRB(r.left, r.top, r.right, r.bottom - label);
    final paint = _outlinePaint..strokeCap = StrokeCap.round;
    final cx = figure.center.dx;
    final headR = math.min(figure.width / 4, figure.height / 6);
    final neck = figure.top + headR * 2;
    final hip = figure.top + figure.height * 0.65;
    final arms = figure.top + figure.height * 0.4;
    final reach = figure.width / 2 - AppSizes.diagramStroke;
    canvas
      ..drawCircle(Offset(cx, figure.top + headR), headR, paint)
      ..drawLine(Offset(cx, neck), Offset(cx, hip), paint)
      ..drawLine(Offset(cx - reach, arms), Offset(cx + reach, arms), paint)
      ..drawLine(Offset(cx, hip), Offset(cx - reach, figure.bottom), paint)
      ..drawLine(Offset(cx, hip), Offset(cx + reach, figure.bottom), paint);
    if (n.text.isEmpty) return;
    final width = math.max(r.width, DiagramLimits.nodeWidth);
    final text = _layout(n.text, maxWidth: width);
    text
      ..paint(
        canvas,
        Offset(
          cx - text.width / 2,
          r.bottom - label + (label - text.height) / 2,
        ),
      )
      ..dispose();
  }

  /// Frame: an outline and its title in the top-left corner.
  void _paintFrame(Canvas canvas, DiagramNode n, Path path) {
    canvas.drawPath(path, _outlinePaint);
    if (n.text.isEmpty) return;
    final r = DiagramGeometry.rectOf(n);
    _layout(
        n.text,
        maxWidth: math.max<double>(0, r.width - AppSizes.diagramPadding * 2),
        align: TextAlign.start,
        weight: FontWeight.w600,
      )
      ..paint(
        canvas,
        r.topLeft +
            const Offset(AppSizes.diagramPadding, AppSizes.diagramPadding / 2),
      )
      ..dispose();
  }

  /// Class / table box: bold centered name, then sections (attributes,
  /// methods) with lines between them.
  void _paintClass(Canvas canvas, DiagramNode n, Path path) {
    final r = DiagramGeometry.rectOf(n);
    final sections = DiagramText.sections(n.text);
    final lineH = _lineHeight;
    const pad = AppSizes.diagramPadding;
    final nameH = math.min(r.height, lineH + pad);
    final rest = sections.skip(1).toList();
    final lines = rest.fold<int>(0, (s, x) => s + math.max(1, x.length));
    final per = lines == 0 ? 0.0 : (r.height - nameH) / lines;
    final width = math.max<double>(0, r.width - pad * 2);
    final name = _layout(
      sections.first.join(' '),
      maxWidth: width,
      weight: FontWeight.w600,
    );
    canvas
      ..save()
      ..clipPath(path);
    name
      ..paint(
        canvas,
        Offset(r.center.dx - name.width / 2, r.top + (nameH - name.height) / 2),
      )
      ..dispose();
    var y = r.top + nameH;
    final divider = _outlinePaint;
    for (final section in rest) {
      canvas.drawLine(Offset(r.left, y), Offset(r.right, y), divider);
      final rows = math.max(1, section.length);
      for (final (i, line) in section.indexed) {
        final text = _layout(line, maxWidth: width, align: TextAlign.start);
        text
          ..paint(
            canvas,
            Offset(r.left + pad, y + i * per + (per - text.height) / 2),
          )
          ..dispose();
      }
      y += rows * per;
    }
    canvas
      ..restore()
      ..drawPath(path, _outlinePaint);
  }

  /// Height of a picture's caption strip.
  double _captionHeight(DiagramNode n) => n.text.isEmpty
      ? 0
      : math.min(
          n.height / 2,
          textScaler.scale(palette.text.fontSize ?? 14) * 2 +
              AppSizes.diagramPadding,
        );

  /// The picture fills the box above its caption (cropped to fit); a
  /// placeholder while it loads or when the file is missing.
  void _paintImage(Canvas canvas, DiagramNode n, Path outline) {
    final r = DiagramGeometry.rectOf(n);
    final area = Rect.fromLTRB(
      r.left,
      r.top,
      r.right,
      r.bottom - _captionHeight(n),
    );
    final image = n.image == null ? null : images[n.image];
    if (image == null) {
      final icon = TextPainter(
        text: TextSpan(
          text: String.fromCharCode(Icons.image_outlined.codePoint),
          style: TextStyle(
            fontFamily: Icons.image_outlined.fontFamily,
            package: Icons.image_outlined.fontPackage,
            fontSize: math.min(area.width, area.height) / 3,
            color: palette.edge,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      icon
        ..paint(canvas, area.center - Offset(icon.width / 2, icon.height / 2))
        ..dispose();
      return;
    }
    canvas
      ..save()
      ..clipPath(outline);
    paintImage(canvas: canvas, rect: area, image: image, fit: BoxFit.cover);
    canvas.restore();
  }

  /// Text inside the box (diamond and ellipse keep to their inner area),
  /// centered, cut with "…" when it does not fit. A picture's text is a
  /// caption under it.
  void _paintText(Canvas canvas, DiagramNode n) {
    final inset = switch (n.shape) {
      DiagramShape.diamond => 0.25,
      DiagramShape.ellipse => 0.15,
      _ => 0.0,
    };
    final box = DiagramGeometry.rectOf(n);
    final area =
        (n.shape == DiagramShape.image
                ? Rect.fromLTRB(
                    box.left,
                    box.bottom - _captionHeight(n),
                    box.right,
                    box.bottom,
                  )
                : box)
            .deflate(AppSizes.diagramPadding);
    final inner = Rect.fromLTRB(
      area.left + area.width * inset,
      area.top + area.height * inset,
      area.right - area.width * inset,
      area.bottom - area.height * inset,
    );
    if (inner.width <= 0 || inner.height <= 0) return;
    final probe = TextPainter(
      text: TextSpan(text: 'Ag', style: palette.text),
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
    )..layout();
    final lines = math.max(1, (inner.height / probe.height).floor());
    probe.dispose();
    final painter = TextPainter(
      text: TextSpan(text: n.text, style: palette.text),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: lines,
      ellipsis: '…',
    )..layout(maxWidth: inner.width);
    painter
      ..paint(
        canvas,
        Offset(
          inner.left + (inner.width - painter.width) / 2,
          inner.top + (inner.height - painter.height) / 2,
        ),
      )
      ..dispose();
  }

  void _paintEdge(Canvas canvas, DiagramEdge e) {
    final points = DiagramGeometry.edgePath(doc, e);
    if (points == null) return;
    final selected = e.id == selectedEdge;
    final color = selected ? palette.accent : palette.edge;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..color = color
      ..strokeWidth =
          AppSizes.diagramStroke * (selected ? AppSizes.selectedBorder : 1)
      ..strokeJoin = StrokeJoin.round;
    var path = Path()..moveTo(points.first.dx, points.first.dy);
    for (final p in points.skip(1)) {
      path.lineTo(p.dx, p.dy);
    }
    if (e.dashed) path = _dash(path);
    canvas.drawPath(path, stroke);
    final fill = Paint()..color = color;
    if (e.arrowEnd) {
      _arrowHead(
        canvas,
        points[points.length - 2],
        points.last,
        fill,
        e.headEnd,
        color,
      );
    }
    if (e.arrowStart) {
      _arrowHead(canvas, points[1], points.first, fill, e.headStart, color);
    }
    if (e.label.isNotEmpty) _paintLabel(canvas, e.label, points);
    if (e.startLabel.isNotEmpty) {
      _paintEndLabel(canvas, e.startLabel, points[1], points.first);
    }
    if (e.endLabel.isNotEmpty) {
      _paintEndLabel(
        canvas,
        e.endLabel,
        points[points.length - 2],
        points.last,
      );
    }
  }

  /// [path] cut into dashes.
  static Path _dash(Path path) {
    const on = AppSizes.diagramArrowHead * 0.8;
    const off = AppSizes.diagramArrowHead * 0.5;
    final dashed = Path();
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += on + off) {
        dashed.addPath(metric.extractPath(d, d + on), Offset.zero);
      }
    }
    return dashed;
  }

  /// Head points of [head] at [tip], pointing away from [from].
  static List<Offset> headPoints(Offset from, Offset tip, DiagramHead head) {
    final d = tip - from;
    if (d.distance == 0) return const [];
    final u = d / d.distance;
    const len = AppSizes.diagramArrowHead;
    final side = Offset(-u.dy, u.dx);
    switch (head) {
      case DiagramHead.arrow:
      case DiagramHead.triangle:
        final size = head == DiagramHead.triangle ? len * 1.3 : len;
        final base = tip - u * size;
        return [tip, base + side * (size / 2), base - side * (size / 2)];
      case DiagramHead.diamond:
      case DiagramHead.openDiamond:
        const size = len * 1.6;
        final mid = tip - u * (size / 2);
        return [
          tip,
          mid + side * (size / 3.2),
          tip - u * size,
          mid - side * (size / 3.2),
        ];
    }
  }

  void _arrowHead(
    Canvas canvas,
    Offset from,
    Offset tip,
    Paint paint, [
    DiagramHead head = DiagramHead.arrow,
    Color? color,
  ]) {
    final points = headPoints(from, tip, head);
    if (points.isEmpty) return;
    final path = Path()..addPolygon(points, true);
    final hollow =
        head == DiagramHead.triangle || head == DiagramHead.openDiamond;
    if (!hollow) {
      canvas.drawPath(path, paint);
      return;
    }
    canvas
      ..drawPath(path, Paint()..color = palette.background)
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = color ?? paint.color
          ..strokeWidth = AppSizes.diagramStroke
          ..strokeJoin = StrokeJoin.round,
      );
  }

  /// Where an end text sits: beside the line, near [end].
  static Offset endLabelAt(Offset from, Offset end) {
    final d = end - from;
    if (d.distance == 0) return end;
    final u = d / d.distance;
    const away = AppSizes.diagramArrowHead * 1.8;
    return end - u * away + Offset(-u.dy, u.dx) * away;
  }

  void _paintEndLabel(Canvas canvas, String text, Offset from, Offset end) {
    final painter = _layout(text, maxWidth: DiagramLimits.nodeWidth / 2);
    final at = endLabelAt(from, end);
    painter
      ..paint(canvas, at - Offset(painter.width / 2, painter.height / 2))
      ..dispose();
  }

  void _paintLabel(Canvas canvas, String label, List<Offset> points) {
    final at = DiagramGeometry.midpoint(points);
    final painter = TextPainter(
      text: TextSpan(
        text: label,
        style: palette.text.copyWith(
          fontSize: (palette.text.fontSize ?? 14) * 0.85,
        ),
      ),
      textAlign: TextAlign.center,
      textDirection: TextDirection.ltr,
      textScaler: textScaler,
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: DiagramLimits.nodeWidth);
    final box = Rect.fromCenter(
      center: at,
      width: painter.width + AppSizes.diagramPadding,
      height: painter.height + AppSizes.diagramPadding / 2,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        box,
        const Radius.circular(AppSizes.diagramPadding),
      ),
      Paint()..color = palette.background,
    );
    painter
      ..paint(
        canvas,
        Offset(at.dx - painter.width / 2, at.dy - painter.height / 2),
      )
      ..dispose();
  }

  void _paintSelection(Canvas canvas) {
    final accent = palette.accent;
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = accent
      ..strokeWidth = AppSizes.selectedBorder / scale;
    final handleFill = Paint()..color = palette.background;
    final selected = [
      for (final n in doc.nodes)
        if (selectedNodes.contains(n.id)) n,
    ];
    for (final n in selected) {
      canvas.drawRect(
        DiagramGeometry.rectOf(n).inflate(AppSizes.diagramPadding / 2 / scale),
        line,
      );
    }
    // Selected groups: a faint frame around all their boxes.
    final groups = {
      for (final n in selected)
        if (n.group != null) n.group,
    };
    final frame = Paint()
      ..style = PaintingStyle.stroke
      ..color = accent.withValues(alpha: AppOpacity.dragging)
      ..strokeWidth = AppSizes.diagramStroke / scale;
    for (final g in groups) {
      final members = [
        for (final n in doc.nodes)
          if (n.group == g) DiagramGeometry.rectOf(n),
      ];
      final bounds = members.reduce((a, b) => a.expandToInclude(b));
      canvas.drawRect(
        bounds.inflate(AppSizes.diagramPadding * 2 / scale),
        frame,
      );
    }
    if (selected.length == 1) {
      final n = selected.single;
      final resize = DiagramHandles.resize(n, scale);
      canvas
        ..drawRect(resize, handleFill)
        ..drawRect(resize, line);
      final connect = DiagramHandles.connect(n, scale);
      canvas
        ..drawOval(connect, Paint()..color = accent)
        ..drawOval(connect, line);
    }
    final from = connectFrom == null ? null : doc.node(connectFrom!);
    final to = connectTo;
    if (from != null && to != null) {
      final start = DiagramGeometry.boundaryPoint(from, to);
      canvas.drawLine(start, to, line);
      _arrowHead(canvas, start, to, Paint()..color = accent);
    }
  }

  @override
  bool shouldRepaint(DiagramPainter old) =>
      old.doc != doc ||
      old.scale != scale ||
      old.pan != pan ||
      !setEquals(old.selectedNodes, selectedNodes) ||
      old.selectedEdge != selectedEdge ||
      old.connectFrom != connectFrom ||
      old.connectTo != connectTo ||
      old.showGrid != showGrid ||
      old.palette != palette ||
      !mapEquals(old.images, images);
}

/// A diagram as a PNG image (no grid, no selection).
abstract final class DiagramImage {
  /// Pixels per canvas unit.
  static const double pixelRatio = 2;

  /// Longest side in pixels.
  static const double maxSide = 6000;

  /// PNG bytes of [doc] with a margin; `null` for an empty diagram.
  static Future<Uint8List?> png(
    DiagramDoc doc,
    DiagramPalette palette, {
    Map<String, ui.Image> images = const {},

    /// Only this part of the canvas (a presentation frame).
    Rect? region,
  }) async {
    final bounds = DiagramGeometry.bounds(doc);
    if (bounds == null) return null;
    final area = region ?? bounds.inflate(AppSizes.diagramExportMargin);
    final ratio = math.min(
      pixelRatio,
      maxSide / math.max(area.width, area.height),
    );
    final width = (area.width * ratio).ceil();
    final height = (area.height * ratio).ceil();
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder)
      ..scale(ratio)
      ..clipRect(Offset.zero & area.size)
      ..drawRect(Offset.zero & area.size, Paint()..color = palette.background);
    DiagramPainter(
      doc: doc,
      palette: palette,
      pan: -area.topLeft,
      showGrid: false,
      images: images,
    ).paint(canvas, area.size);
    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      return data!.buffer.asUint8List();
    } finally {
      image.dispose();
      picture.dispose();
    }
  }
}
