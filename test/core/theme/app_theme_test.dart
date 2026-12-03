import 'package:dijital_dunyam/core/theme/app_colors.dart';
import 'package:dijital_dunyam/core/theme/app_shapes.dart';
import 'package:dijital_dunyam/core/theme/app_theme.dart';
import 'package:dijital_dunyam/core/theme/app_theme_style.dart';
import 'package:dijital_dunyam/core/theme/app_typography.dart';
import 'package:dijital_dunyam/features/settings/domain/appearance_settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

void main() {
  group('AppTheme.of', () {
    for (final style in AppThemeStyle.values) {
      for (final brightness in Brightness.values) {
        test('${style.name}/${brightness.name} is complete', () {
          final theme = AppTheme.of(style, brightness);
          expect(theme.brightness, brightness);
          expect(
            theme.extension<AppColors>(),
            AppColors.from(AppTheme.paletteOf(style), brightness),
          );
          expect(theme.extension<AppShapes>(), AppShapes.of(style));
          expect(
            theme.textTheme.bodyMedium?.fontFamily,
            AppTypography.fontFamilyOf(style),
          );
        });
      }
    }

    test('is cached per style and brightness', () {
      expect(
        identical(
          AppTheme.of(AppThemeStyle.warm, Brightness.dark),
          AppTheme.of(AppThemeStyle.warm, Brightness.dark),
        ),
        isTrue,
      );
    });

    test('styles really differ (canvas, accents, radius, font)', () {
      final calm = AppTheme.of(AppThemeStyle.calm, Brightness.light);
      final warm = AppTheme.of(AppThemeStyle.warm, Brightness.light);
      final luxe = AppTheme.of(AppThemeStyle.luxe, Brightness.light);
      final backgrounds = {
        for (final t in [calm, warm, luxe])
          t.extension<AppColors>()!.background,
      };
      expect(backgrounds, hasLength(3));
      expect(
        warm.extension<AppShapes>()!.md,
        greaterThan(calm.extension<AppShapes>()!.md),
      );
      expect(
        luxe.extension<AppShapes>()!.md,
        lessThan(calm.extension<AppShapes>()!.md),
      );
    });
  });

  test('AppColors.lerp interpolates between light and dark', () {
    final light = AppColors.from(
      AppTheme.paletteOf(AppThemeStyle.calm),
      .light,
    );
    final dark = AppColors.from(AppTheme.paletteOf(AppThemeStyle.calm), .dark);
    final mid = light.lerp(dark, 0.5);
    expect(mid.notes, isNot(light.notes));
    expect(light.lerp(null, 0.5), light);
  });

  test('AppShapes.lerp interpolates radii', () {
    final mid = AppShapes.of(AppThemeStyle.luxe)
        .lerp(AppShapes.of(AppThemeStyle.warm), 0.5);
    expect(mid.md, 14);
  });

  for (final style in AppThemeStyle.values) {
    for (final brightness in Brightness.values) {
      testWidgets(
        'app renders without errors: ${style.name}/${brightness.name}',
        (tester) async {
          await tester.pumpAppAt(
            const Size(400, 800),
            deps: TestDeps(
              settings: InMemorySettingsRepository(
                appearance: AppearanceSettings(
                  style: style,
                  mode: brightness == Brightness.dark
                      ? AppThemeMode.dark
                      : AppThemeMode.light,
                ),
              ),
            ),
          );
          final context = tester.element(find.byType(Scaffold).first);
          expect(Theme.of(context).brightness, brightness);
          expect(Theme.of(context).extension<AppShapes>(), AppShapes.of(style));
          expect(tester.takeException(), isNull);
        },
      );
    }
  }

  testWidgets('system mode follows the platform brightness', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await tester.pumpAppAt(const Size(400, 800));
    final context = tester.element(find.byType(Scaffold).first);
    expect(Theme.of(context).brightness, Brightness.dark);
  });

  test('selected segments and chips stay readable in every style', () {
    for (final style in AppThemeStyle.values) {
      for (final brightness in Brightness.values) {
        final s = AppTheme.of(style, brightness).colorScheme;
        expect(
          AppTheme.contrast(s.secondaryContainer, s.onSecondaryContainer),
          greaterThanOrEqualTo(AppTheme.minSelectedContrast),
          reason: '${style.name} ${brightness.name}',
        );
      }
    }
  });
}
