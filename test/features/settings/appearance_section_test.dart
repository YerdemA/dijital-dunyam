import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/theme/app_shapes.dart';
import 'package:dijital_dunyam/core/theme/app_theme_style.dart';
import 'package:dijital_dunyam/features/settings/domain/appearance_settings.dart';
import 'package:dijital_dunyam/features/settings/presentation/appearance_section.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();

  Future<TestDeps> openSettings(WidgetTester tester, Size size) async {
    final d = await tester.pumpAppAt(size);
    await tester.tap(find.byTooltip(l10n.settingsTitle));
    await tester.pumpAndSettle();
    return d;
  }

  ThemeData currentTheme(WidgetTester tester) =>
      Theme.of(tester.element(find.byType(AppearanceSection)));

  testWidgets('shows the three styles and the mode selector', (tester) async {
    await openSettings(tester, const Size(400, 900));
    expect(find.text(l10n.appearanceSectionTitle), findsOneWidget);
    for (final name in [
      l10n.themeStyleCalm,
      l10n.themeStyleWarm,
      l10n.themeStyleLuxe,
    ]) {
      expect(find.text(name), findsOneWidget);
    }
    expect(find.text(l10n.themeModeSystem), findsOneWidget);
  });

  testWidgets('picking luxe re-themes the app (dark) and saves it', (
    tester,
  ) async {
    final deps = await openSettings(tester, const Size(400, 900));
    expect(currentTheme(tester).brightness, Brightness.light);

    await tester.tap(find.byKey(AppearanceSection.styleCardKey(.luxe)));
    await tester.pumpAndSettle();

    final theme = currentTheme(tester);
    expect(theme.brightness, Brightness.dark);
    expect(theme.extension<AppShapes>(), AppShapes.of(AppThemeStyle.luxe));
    expect(
      deps.settings.appearance,
      const AppearanceSettings(
        style: AppThemeStyle.luxe,
        mode: AppThemeMode.dark,
      ),
    );

    await tester.tap(
      find.descendant(
        of: find.byType(SegmentedButton<AppThemeMode>),
        matching: find.text(l10n.themeModeLight),
      ),
    );
    await tester.pumpAndSettle();
    expect(currentTheme(tester).brightness, Brightness.light);
    expect(deps.settings.appearance.mode, AppThemeMode.light);
  });

  for (final width in [320.0, 1280.0]) {
    testWidgets('lays out without overflow at ${width.toInt()} px', (
      tester,
    ) async {
      await openSettings(tester, Size(width, 900));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('works with large system text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 1.6;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openSettings(tester, const Size(400, 900));
    expect(tester.takeException(), isNull);
  });
}
