import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/features/auth/presentation/account_section.dart';
import 'package:dijital_dunyam/features/auth/presentation/auth_page.dart';
import 'package:dijital_dunyam/features/legal/presentation/privacy_policy_page.dart';
import 'package:dijital_dunyam/features/settings/presentation/settings_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const size = Size(400, 900);

  Future<void> openSettings(WidgetTester tester, TestDeps deps) async {
    await tester.pumpAppAt(size, deps: deps);
    await tester.tap(find.byTooltip(l10n.settingsTitle));
    await tester.pumpAndSettle();
  }

  Future<void> waitForText(WidgetTester tester, String text) async {
    for (
      var i = 0;
      i < 50 && find.textContaining(text).evaluate().isEmpty;
      i++
    ) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
  }

  testWidgets('Settings > Hakkında opens the policy', (tester) async {
    await openSettings(tester, TestDeps());
    await tester.scrollUntilVisible(
      find.byKey(SettingsPage.privacyKey),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.byKey(SettingsPage.privacyKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SettingsPage.privacyKey));
    await tester.pump(const Duration(milliseconds: 400));
    await waitForText(tester, 'Veri sorumlusu');

    expect(find.byType(PrivacyPolicyPage), findsOneWidget);
    expect(find.text('Şebbo Gizlilik Politikası'), findsOneWidget);
    expect(find.text('1. Veri sorumlusu'), findsOneWidget);
    // Markdown markers are not shown.
    expect(find.textContaining('**'), findsNothing);
    expect(find.textContaining('## '), findsNothing);
  });

  testWidgets('sign up shows the consent note and links the policy', (
    tester,
  ) async {
    await openSettings(tester, TestDeps(auth: FakeAuthRepository()));
    await tester.tap(find.byKey(AccountSection.signInKey));
    await tester.pumpAndSettle();
    expect(find.text(l10n.authConsent), findsNothing);

    await tester.tap(find.text(l10n.authSignUpTitle).first);
    await tester.pumpAndSettle();
    expect(find.text(l10n.authConsent), findsOneWidget);

    await tester.tap(find.byKey(AuthPage.privacyKey));
    await tester.pump(const Duration(milliseconds: 400));
    await waitForText(tester, 'Veri sorumlusu');
    expect(find.byType(PrivacyPolicyPage), findsOneWidget);
  });
}
