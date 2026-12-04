import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';
import 'package:dijital_dunyam/features/settings/presentation/desktop_background_controller.dart';
import 'package:dijital_dunyam/features/settings/presentation/desktop_background_section.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const size = Size(400, 1400);

  Future<TestDeps> open(WidgetTester tester, TestDeps deps) async {
    await tester.pumpAppAt(size, deps: deps);
    final container = ProviderScope.containerOf(
      tester.element(find.byType(MaterialApp)),
    );
    await container.read(desktopBackgroundControllerProvider.notifier).start();
    await tester.tap(find.byTooltip(l10n.settingsTitle));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(DesktopBackgroundSection.launchAtLoginKey),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    return deps;
  }

  testWidgets('hidden where there is no notification area', (tester) async {
    await tester.pumpAppAt(size);
    await tester.tap(find.byTooltip(l10n.settingsTitle));
    await tester.pumpAndSettle();
    expect(find.text(l10n.desktopSectionTitle), findsNothing);
  });

  testWidgets('starts the tray; switches keep running and login', (
    tester,
  ) async {
    final deps = TestDeps()..tray.supportedHere = true;
    await open(tester, deps);
    expect(deps.tray.started?.quit, l10n.trayQuit);
    expect(deps.tray.keepRunning, isTrue, reason: 'on by default');

    await tester.tap(find.byKey(DesktopBackgroundSection.keepRunningKey));
    await tester.pumpAndSettle();
    expect(deps.tray.keepRunning, isFalse);
    expect(deps.settings.flags[SettingsFlag.closeQuitsApp], isTrue);

    await tester.tap(find.byKey(DesktopBackgroundSection.launchAtLoginKey));
    await tester.pumpAndSettle();
    expect(deps.tray.login, isTrue);

    deps.tray.loginWorks = false;
    await tester.tap(find.byKey(DesktopBackgroundSection.launchAtLoginKey));
    await tester.pumpAndSettle();
    expect(deps.tray.login, isTrue);
    expect(find.text(l10n.desktopLaunchAtLoginFailed), findsOneWidget);
  });

  testWidgets('a stored "close quits" choice is used at start', (tester) async {
    final deps = TestDeps()..tray.supportedHere = true;
    deps.settings.flags[SettingsFlag.closeQuitsApp] = true;
    deps.tray.login = true;
    await open(tester, deps);
    expect(deps.tray.keepRunning, isFalse);
    final login = tester.widget<SwitchListTile>(
      find.byKey(DesktopBackgroundSection.launchAtLoginKey),
    );
    expect(login.value, isTrue);
  });
}
