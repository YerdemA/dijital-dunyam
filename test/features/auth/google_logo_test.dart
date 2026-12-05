import 'package:dijital_dunyam/features/auth/presentation/google_logo.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('SvgPathParser', () {
    test('absolute and relative lines, H/V and close', () {
      final p = SvgPathParser.parse('M10 10h20v5l-5 5H10z');
      expect(p.getBounds(), const Rect.fromLTRB(10, 10, 30, 20));
    });

    test('repeated curve groups and numbers without separators', () {
      // Two cubics after one C, ".5" and "-.5" numbers.
      final p = SvgPathParser.parse('M0 0C0 0 .5 0 10 0 10 0 10-.5 10 10z');
      final b = p.getBounds();
      expect(b.left, 0);
      expect(b.right, 10);
      expect(b.bottom, 10);
    });

    test('S mirrors the previous control point', () {
      final p = SvgPathParser.parse('M0 0c0 10 10 10 10 0s10-10 10 0');
      final b = p.getBounds();
      expect(b.left, 0);
      expect(b.right, 20);
      expect(b.top, lessThan(0), reason: 'second hump goes up');
      expect(b.bottom, greaterThan(0), reason: 'first hump goes down');
    });

    test('unsupported command is an error', () {
      expect(
        () => SvgPathParser.parse('M0 0A1 1 0 0 0 5 5'),
        throwsFormatException,
      );
    });
  });

  testWidgets('logo paints at the icon size without errors', (tester) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Center(
          child: IconTheme(data: IconThemeData(size: 20), child: GoogleLogo()),
        ),
      ),
    );
    expect(tester.getSize(find.byType(GoogleLogo)), const Size.square(20));
    expect(tester.takeException(), isNull);
  });
}
