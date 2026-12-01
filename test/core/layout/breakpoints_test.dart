import 'package:dijital_dunyam/core/layout/breakpoints.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('WindowSizeClass.fromWidth uses 600 / 1200 breakpoints', () {
    expect(WindowSizeClass.fromWidth(0), WindowSizeClass.compact);
    expect(WindowSizeClass.fromWidth(599.9), WindowSizeClass.compact);
    expect(WindowSizeClass.fromWidth(600), WindowSizeClass.medium);
    expect(WindowSizeClass.fromWidth(1199.9), WindowSizeClass.medium);
    expect(WindowSizeClass.fromWidth(1200), WindowSizeClass.expanded);
  });
}
