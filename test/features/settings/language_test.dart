import 'dart:convert';
import 'dart:io';

import 'package:dijital_dunyam/core/l10n/app_language.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_en.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/notifications/notification_bootstrap.dart';
import 'package:dijital_dunyam/features/settings/presentation/language_tile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  final tr = AppLocalizationsTr();
  final en = AppLocalizationsEn();
  const size = Size(400, 1400);

  test('the English file has every key, placeholder and list part', () {
    Map<String, dynamic> read(String name) =>
        jsonDecode(File('lib/core/l10n/$name').readAsStringSync())
            as Map<String, dynamic>;
    final trArb = read('app_tr.arb');
    final enArb = read('app_en.arb');
    final keys = trArb.keys.where((k) => !k.startsWith('@')).toSet();
    expect(enArb.keys.where((k) => !k.startsWith('@')).toSet(), keys);
    // Simple {name} placeholders (not the words inside plural and select
    // branches).
    final placeholder = RegExp(r'\{([a-zA-Z]+)\}');
    for (final k in keys) {
      final t = trArb[k] as String;
      final e = enArb[k] as String;
      if (!t.contains('plural') && !t.contains(', select,')) {
        expect(
          placeholder.allMatches(e).map((m) => m[1]).toSet(),
          placeholder.allMatches(t).map((m) => m[1]).toSet(),
          reason: k,
        );
      }
      expect('|'.allMatches(e).length, '|'.allMatches(t).length, reason: k);
    }
  });

  test('device languages: English stays English, others are Turkish', () {
    expect(AppLocales.resolve(const Locale('en', 'GB')), const Locale('en'));
    expect(AppLocales.resolve(const Locale('de')), const Locale('tr'));
    expect(AppLocales.resolve(null), const Locale('tr'));
    expect(AppLanguage.parse('en'), AppLanguage.en);
    expect(AppLanguage.parse('xx'), AppLanguage.system);
  });

  testWidgets('an English device gets English', (tester) async {
    final deps = TestDeps()..deviceLocale = const Locale('en', 'US');
    await tester.pumpAppAt(size, deps: deps);
    expect(find.text(en.navToday), findsWidgets);
    expect(find.text(tr.navLibrary), findsNothing);
    expect(appStringsForNotifications().localeName, 'en');
  });

  testWidgets('choosing English in settings switches and is kept', (
    tester,
  ) async {
    final deps = await tester.pumpAppAt(size);
    await tester.tap(find.byTooltip(tr.settingsTitle));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(LanguageTile.tileKey),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.byKey(LanguageTile.tileKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LanguageTile.optionKey(AppLanguage.en)));
    await tester.pumpAndSettle();
    expect(find.text(en.settingsTitle), findsWidgets);
    expect(deps.settings.language, 'en');
    expect(appStringsForNotifications().localeName, 'en');
  });

  testWidgets('a stored choice wins over the device', (tester) async {
    final deps = TestDeps()..deviceLocale = const Locale('en');
    deps.settings.language = 'tr';
    await tester.pumpAppAt(size, deps: deps);
    expect(find.text(tr.navLibrary), findsWidgets);
  });
}
