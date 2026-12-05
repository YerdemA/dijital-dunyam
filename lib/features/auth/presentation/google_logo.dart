import 'package:dijital_dunyam/core/theme/app_palette.dart';
import 'package:flutter/widgets.dart';

/// Google's "G" mark for the "Continue with Google" button (Google's sign-in
/// branding asks for it). Drawn from the official 48×48 outline, so no image
/// asset or SVG package is needed; sized like an icon.
class GoogleLogo extends StatelessWidget {
  const new({super.key, this.size});

  /// Defaults to the surrounding icon size.
  final double? size;

  @override
  Widget build(BuildContext context) {
    final side = size ?? IconTheme.of(context).size ?? 24;
    return ExcludeSemantics(
      child: CustomPaint(
        size: Size.square(side),
        painter: const _GoogleLogoPainter(),
      ),
    );
  }
}

class _GoogleLogoPainter extends CustomPainter {
  const new();

  static const double _viewBox = 48;

  static final List<(Color, Path)> _parts = [
    (
      AppPalette.googleRed,
      SvgPathParser.parse(
        'M24 9.5c3.54 0 6.71 1.22 9.21 3.6l6.85-6.85C35.9 2.38 30.47 0 24 0 '
        '14.62 0 6.51 5.38 2.56 13.22l7.98 6.19C12.43 13.72 17.74 9.5 24 9.5z',
      ),
    ),
    (
      AppPalette.googleBlue,
      SvgPathParser.parse(
        'M46.98 24.55c0-1.57-.15-3.09-.38-4.55H24v9.02h12.94c-.58 2.96-2.26 '
        '5.48-4.78 7.18l7.73 6c4.51-4.18 7.09-10.36 7.09-17.65z',
      ),
    ),
    (
      AppPalette.googleYellow,
      SvgPathParser.parse(
        'M10.53 28.59c-.48-1.45-.76-2.99-.76-4.59s.27-3.14.76-4.59l-7.98-6.19 '
        'C.92 16.46 0 20.12 0 24c0 3.88.92 7.54 2.56 10.78l7.97-6.19z',
      ),
    ),
    (
      AppPalette.googleGreen,
      SvgPathParser.parse(
        'M24 48c6.48 0 11.93-2.13 15.89-5.81l-7.73-6c-2.15 1.45-4.92 2.3-8.16 '
        '2.3-6.26 0-11.57-4.22-13.47-9.91l-7.98 6.19C6.51 42.62 14.62 48 24 '
        '48z',
      ),
    ),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..scale(size.width / _viewBox, size.height / _viewBox);
    final paint = Paint()..isAntiAlias = true;
    for (final (color, path) in _parts) {
      canvas.drawPath(path, paint..color = color);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_GoogleLogoPainter oldDelegate) => false;
}

/// A small SVG path data reader: the commands the logo uses (M, L, H, V, C,
/// S, Z; absolute and relative, with repeated parameter groups).
abstract final class SvgPathParser {
  static final RegExp _token = RegExp(
    r'[A-Za-z]|-?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?',
  );

  static Path parse(String data) {
    final tokens = [for (final m in _token.allMatches(data)) m[0]!];
    final path = Path();
    var i = 0;
    var command = '';
    var x = 0.0;
    var y = 0.0;
    var startX = 0.0;
    var startY = 0.0;
    // Second control point of the last curve, for S.
    double? lastCx;
    double? lastCy;

    bool isCommand(String t) => RegExp('^[A-Za-z]').hasMatch(t);
    double next() => double.parse(tokens[i++]);

    while (i < tokens.length) {
      if (isCommand(tokens[i])) command = tokens[i++];
      final relative = command == command.toLowerCase();
      final dx = relative ? x : 0.0;
      final dy = relative ? y : 0.0;
      switch (command.toUpperCase()) {
        case 'M':
          x = dx + next();
          y = dy + next();
          path.moveTo(x, y);
          startX = x;
          startY = y;
          // Further pairs after M are line-tos.
          command = relative ? 'l' : 'L';
          lastCx = null;
        case 'L':
          x = dx + next();
          y = dy + next();
          path.lineTo(x, y);
          lastCx = null;
        case 'H':
          x = dx + next();
          path.lineTo(x, y);
          lastCx = null;
        case 'V':
          y = dy + next();
          path.lineTo(x, y);
          lastCx = null;
        case 'C':
          final x1 = dx + next();
          final y1 = dy + next();
          final x2 = dx + next();
          final y2 = dy + next();
          x = dx + next();
          y = dy + next();
          path.cubicTo(x1, y1, x2, y2, x, y);
          lastCx = x2;
          lastCy = y2;
        case 'S':
          final x1 = lastCx == null ? x : 2 * x - lastCx;
          final y1 = lastCy == null ? y : 2 * y - lastCy;
          final x2 = dx + next();
          final y2 = dy + next();
          x = dx + next();
          y = dy + next();
          path.cubicTo(x1, y1, x2, y2, x, y);
          lastCx = x2;
          lastCy = y2;
        case 'Z':
          path.close();
          x = startX;
          y = startY;
          lastCx = null;
        default:
          throw FormatException('Unsupported path command', data);
      }
      if (command.toUpperCase() == 'Z' && i < tokens.length) {
        if (!isCommand(tokens[i])) {
          throw FormatException('Numbers after Z', data);
        }
      }
    }
    return path;
  }
}
