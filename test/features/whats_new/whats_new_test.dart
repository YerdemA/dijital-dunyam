import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/features/notes/data/drift_note_repository.dart';
import 'package:dijital_dunyam/features/settings/presentation/settings_page.dart';
import 'package:dijital_dunyam/features/update/domain/update.dart';
import 'package:dijital_dunyam/features/whats_new/domain/release_notes.dart';
import 'package:dijital_dunyam/features/whats_new/presentation/whats_new.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const size = Size(400, 1400);
  const v020 = AppVersion(0, 2, 0);

  test('notes wait for their release; unseen ones are after the seen', () {
    expect(ReleaseNotes.upTo(l10n, const AppVersion(0, 1, 1)), isEmpty);
    expect(ReleaseNotes.upTo(l10n, v020).single.version, v020);
    expect(ReleaseNotes.unseen(l10n, seen: v020, current: v020), isEmpty);
    const v021 = AppVersion(0, 2, 1);
    final fromStart = ReleaseNotes.unseen(
      l10n,
      seen: ReleaseNotes.firstWithoutNotes,
      current: v021,
    );
    expect([for (final n in fromStart) n.version], [v021, v020]);
    expect(fromStart.last.items, hasLength(greaterThan(3)));
    expect(
      ReleaseNotes.unseen(l10n, seen: v020, current: v021).single.version,
      v021,
    );
  });

  Future<TestDeps> start(WidgetTester tester, TestDeps deps) async {
    await tester.pumpAppAt(size, deps: deps);
    for (var i = 0; i < 10; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pumpAndSettle();
    return deps;
  }

  testWidgets('a fresh install sees nothing and remembers the version', (
    tester,
  ) async {
    final deps = await start(tester, TestDeps(version: v020));
    expect(find.byKey(WhatsNewNotice.sheetKey), findsNothing);
    expect(deps.settings.seenVersion, '0.2.0');
  });

  testWidgets('an existing user sees the new notes once', (tester) async {
    final deps = TestDeps(version: v020);
    await tester.runAsync(
      () => DriftNoteRepository(deps.db).createNote(title: 'Eski'),
    );
    await start(tester, deps);
    expect(find.byKey(WhatsNewNotice.sheetKey), findsOneWidget);
    expect(find.text(l10n.whatsNewVersion('0.2.0')), findsOneWidget);
    expect(deps.settings.seenVersion, '0.2.0');

    await tester.tap(find.byKey(WhatsNewNotice.allKey));
    await tester.pumpAndSettle();
    expect(find.byType(WhatsNewPage), findsOneWidget);
  });

  testWidgets('settings open the full list', (tester) async {
    final deps = TestDeps(version: v020)..settings.seenVersion = '0.2.0';
    await start(tester, deps);
    await tester.tap(find.byTooltip(l10n.settingsTitle));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(SettingsPage.whatsNewKey),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.ensureVisible(find.byKey(SettingsPage.whatsNewKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SettingsPage.whatsNewKey));
    await tester.pumpAndSettle();
    expect(find.byType(WhatsNewPage), findsOneWidget);
    expect(find.text(l10n.whatsNew020.split('|').first), findsOneWidget);
  });
}
