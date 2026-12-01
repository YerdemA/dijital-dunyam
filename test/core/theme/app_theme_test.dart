import 'package:dijital_dunyam/core/theme/app_colors.dart';
import 'package:dijital_dunyam/core/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/pump_app.dart';

void main() {
  test('light and dark themes have the right brightness and AppColors', () {
    expect(AppTheme.light.brightness, Brightness.light);
    expect(AppTheme.dark.brightness, Brightness.dark);
    expect(AppTheme.light.extension<AppColors>(), AppColors.light);
    expect(AppTheme.dark.extension<AppColors>(), AppColors.dark);
  });

  test('AppColors.lerp interpolates between light and dark', () {
    final mid = AppColors.light.lerp(AppColors.dark, 0.5);
    expect(mid.notes, isNot(AppColors.light.notes));
    expect(AppColors.light.lerp(null, 0.5), AppColors.light);
  });

  for (final brightness in Brightness.values) {
    testWidgets('app renders without errors in ${brightness.name} mode', (
      tester,
    ) async {
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      await tester.pumpAppAt(const Size(400, 800));
      final context = tester.element(find.byType(Scaffold).first);
      expect(Theme.of(context).brightness, brightness);
      expect(tester.takeException(), isNull);
    });
  }
}
