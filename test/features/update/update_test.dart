import 'dart:convert';

import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/features/update/data/github_update_source.dart';
import 'package:dijital_dunyam/features/update/domain/update.dart';
import 'package:dijital_dunyam/features/update/presentation/update_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  final page = Uri.parse(
    'https://github.com/YerdemA/dijital-dunyam/releases/tag/v0.2.0',
  );

  group('AppVersion', () {
    test('parses tags and pubspec versions', () {
      expect(AppVersion.tryParse('v0.1.2'), const AppVersion(0, 1, 2));
      expect(AppVersion.tryParse('1.10.0+7'), const AppVersion(1, 10, 0));
      expect(AppVersion.tryParse('latest'), isNull);
      expect(AppVersion.tryParse('1.2'), isNull);
    });

    test('compares numerically', () {
      expect(const AppVersion(0, 10, 0) > const AppVersion(0, 9, 9), isTrue);
      expect(const AppVersion(1, 0, 0) > const AppVersion(0, 99, 99), isTrue);
      expect(const AppVersion(0, 1, 1) > const AppVersion(0, 1, 1), isFalse);
      expect('${const AppVersion(2, 0, 1)}', '2.0.1');
    });
  });

  group('GithubUpdateSource', () {
    Future<AppRelease?> latest(http.Client client) =>
        GithubUpdateSource(client).latest();

    test('reads the latest release without personal details', () async {
      late http.Request sent;
      final release = await latest(
        MockClient((request) async {
          sent = request;
          return http.Response(
            jsonEncode({'tag_name': 'v0.2.0', 'html_url': '$page'}),
            200,
          );
        }),
      );
      expect(release?.version, const AppVersion(0, 2, 0));
      expect(release?.pageUrl, page);
      expect(
        '${sent.url}',
        'https://api.github.com/repos/YerdemA/dijital-dunyam/releases/latest',
      );
      expect(sent.headers['User-Agent'], 'Sebbo-update-check');
    });

    test('anything unexpected means "no update"', () async {
      expect(
        await latest(MockClient((_) async => http.Response('{}', 404))),
        isNull,
      );
      expect(
        await latest(MockClient((_) async => throw Exception('offline'))),
        isNull,
      );
      expect(
        await latest(MockClient((_) async => http.Response('nope', 200))),
        isNull,
      );
      expect(
        await latest(
          MockClient(
            (_) async => http.Response(
              jsonEncode({'tag_name': 'v9.0.0', 'html_url': 'http://x.co'}),
              200,
            ),
          ),
        ),
        isNull,
        reason: 'only https pages are opened',
      );
    });
  });

  group('in the app', () {
    const size = Size(1280, 800);

    Future<void> openSettings(WidgetTester tester) async {
      await tester.tap(find.byTooltip(l10n.settingsTitle));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.byKey(UpdateKeys.versionTile),
        200,
        scrollable: find.byType(Scrollable).last,
      );
    }

    testWidgets('a newer release is announced once and opens its page', (
      tester,
    ) async {
      final updates = FakeUpdateSource(
        AppRelease(version: const AppVersion(0, 2, 0), pageUrl: page),
      );
      final deps = await tester.pumpAppAt(
        size,
        deps: TestDeps(updates: updates),
      );
      expect(find.text(l10n.updateAvailable('0.2.0')), findsOneWidget);

      await tester.tap(find.text(l10n.updateDownload));
      await tester.pumpAndSettle();
      expect(deps.openedLinks, [page]);

      await openSettings(tester);
      expect(find.text(l10n.updateAvailableTile('0.1.0', '0.2.0')), findsOne);
      await tester.ensureVisible(find.byKey(UpdateKeys.download));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(UpdateKeys.download));
      expect(deps.openedLinks, [page, page]);
      expect(updates.calls, 1);
      expect(find.text(l10n.updateAvailable('0.2.0')), findsNothing);
    });

    testWidgets('the same or an older release says nothing', (tester) async {
      await tester.pumpAppAt(
        size,
        deps: TestDeps(
          updates: FakeUpdateSource(
            AppRelease(version: const AppVersion(0, 1, 0), pageUrl: page),
          ),
        ),
      );
      expect(find.byType(SnackBar), findsNothing);
      await openSettings(tester);
      expect(find.text('0.1.0'), findsOneWidget);
      expect(find.byKey(UpdateKeys.download), findsNothing);
    });

    testWidgets('phones show the version only', (tester) async {
      await tester.pumpAppAt(const Size(400, 860));
      await openSettings(tester);
      expect(find.text('0.1.0'), findsOneWidget);
      expect(find.byKey(UpdateKeys.download), findsNothing);
    });
  });
}
