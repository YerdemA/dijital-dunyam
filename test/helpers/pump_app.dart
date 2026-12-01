import 'package:dijital_dunyam/app.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

extension PumpApp on WidgetTester {
  /// Pumps the whole app at a logical window [size].
  Future<void> pumpAppAt(Size size) async {
    view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(view.reset);
    await pumpWidget(const ProviderScope(child: DijitalDunyamApp()));
    await pumpAndSettle();
  }

  /// Resizes the test window and settles.
  Future<void> resizeTo(Size size) async {
    view.physicalSize = size;
    await pumpAndSettle();
  }
}
