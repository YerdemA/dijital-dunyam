import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/links/app_links.dart';
import 'package:dijital_dunyam/features/settings/presentation/feedback_tiles.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const size = Size(400, 860);

  Future<TestDeps> openSettings(
    WidgetTester tester, {
    bool links = true,
  }) async {
    final deps = TestDeps()..linksOpen = links;
    await tester.pumpAppAt(size, deps: deps);
    await tester.tap(find.byTooltip(l10n.settingsTitle));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(FeedbackKeys.issue),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    return deps;
  }

  test('the feedback mail keeps spaces and line breaks readable', () {
    final uri = AppLinks.feedbackMail(
      subject: 'Şebbo geri bildirim',
      body: 'a b\nc',
    );
    expect(
      '$uri',
      'mailto:${AppLinks.contactEmail}'
          '?subject=%C5%9Eebbo%20geri%20bildirim&body=a%20b%0Ac',
    );
  });

  testWidgets('feedback opens a mail with the version and platform only', (
    tester,
  ) async {
    final deps = await openSettings(tester);
    await tester.ensureVisible(find.byKey(FeedbackKeys.mail));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(FeedbackKeys.mail));
    await tester.pumpAndSettle();

    final mail = deps.openedLinks.single;
    expect(mail.scheme, 'mailto');
    expect(mail.path, AppLinks.contactEmail);
    final query = Uri.decodeComponent(mail.query);
    expect(query, contains('subject=${l10n.feedbackMailSubject}'));
    // The test platform is Android.
    expect(query, contains(l10n.feedbackMailBody('0.1.0', 'Android')));

    await tester.ensureVisible(find.byKey(FeedbackKeys.issue));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(FeedbackKeys.issue));
    await tester.pump();
    expect(deps.openedLinks.last, AppLinks.newIssue);
  });

  testWidgets('without a mail app the address can be copied', (tester) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await openSettings(tester, links: false);
    await tester.ensureVisible(find.byKey(FeedbackKeys.mail));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(FeedbackKeys.mail));
    await tester.pumpAndSettle();

    expect(
      find.text(l10n.feedbackNoMailApp(AppLinks.contactEmail)),
      findsOneWidget,
    );
    await tester.tap(find.text(l10n.feedbackCopyAddress));
    await tester.pump();
    expect(copied, [AppLinks.contactEmail]);
  });
}
