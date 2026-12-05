import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/features/auth/domain/auth.dart';
import 'package:dijital_dunyam/features/auth/presentation/account_section.dart';
import 'package:dijital_dunyam/features/sync/data/sync_providers.dart';
import 'package:dijital_dunyam/features/sync/domain/sync.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const size = Size(400, 900);
  const user = AuthUser(id: 'u1', email: 'a@b.co');

  /// Lets real database work and the fake cloud finish.
  Future<void> settle(WidgetTester tester, bool Function() done) async {
    for (var i = 0; i < 100 && !done(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    await tester.pump();
  }

  Future<TestDeps> openSettings(WidgetTester tester, TestDeps deps) async {
    await tester.runAsync(
      () => deps.db
          .into(deps.db.notes)
          .insert(NotesCompanion.insert(title: const Value('Market'))),
    );
    await tester.pumpAppAt(size, deps: deps);
    await tester.tap(find.byTooltip(l10n.settingsTitle));
    await tester.pump(const Duration(milliseconds: 400));
    return deps;
  }

  testWidgets('signed in at start: syncs and shows when', (tester) async {
    final remote = FakeSyncRemote();
    final deps = await openSettings(
      tester,
      TestDeps(
        auth: FakeAuthRepository(signedIn: user),
        remote: remote,
      ),
    );

    await settle(tester, () => remote.rows('notes').isNotEmpty);
    await settle(
      tester,
      () => find.textContaining('Son eşitleme').evaluate().isNotEmpty,
    );

    expect(remote.rows('notes').single['title'], 'Market');
    expect(find.textContaining('Son eşitleme'), findsOneWidget);
    expect(find.byKey(AccountSection.syncNowKey), findsOneWidget);
    expect(deps.db, isNotNull);
  });

  testWidgets('offline: says so, "sync now" retries', (tester) async {
    final remote = FakeSyncRemote()..failNext = SyncFailure.network;
    await openSettings(
      tester,
      TestDeps(
        auth: FakeAuthRepository(signedIn: user),
        remote: remote,
      ),
    );
    await settle(
      tester,
      () => find.text(l10n.syncStatusOffline).evaluate().isNotEmpty,
    );
    expect(find.text(l10n.syncStatusOffline), findsOneWidget);

    await tester.tap(find.byKey(AccountSection.syncNowKey));
    await settle(tester, () => remote.rows('notes').isNotEmpty);
    await settle(
      tester,
      () => find.textContaining('Son eşitleme').evaluate().isNotEmpty,
    );
    expect(find.textContaining('Son eşitleme'), findsOneWidget);
  });

  testWidgets('a local edit is sent after a short pause', (tester) async {
    final remote = FakeSyncRemote();
    final deps = await openSettings(
      tester,
      TestDeps(
        auth: FakeAuthRepository(signedIn: user),
        remote: remote,
      ),
    );
    await settle(tester, () => remote.rows('notes').isNotEmpty);
    await settle(tester, () => false);

    await tester.runAsync(
      () => deps.db
          .update(deps.db.notes)
          .write(
            NotesCompanion(
              title: const Value('Market + süt'),
              updatedAt: Value(DateTime.now().toUtc()),
            ),
          ),
    );
    await tester.pump(SyncController.debounce + const Duration(seconds: 1));
    await settle(
      tester,
      () => remote.rows('notes').single['title'] == 'Market + süt',
    );

    expect(remote.rows('notes').single['title'], 'Market + süt');
  });

  testWidgets('a change from another device arrives live', (tester) async {
    final remote = FakeSyncRemote();
    final deps = await openSettings(
      tester,
      TestDeps(
        auth: FakeAuthRepository(signedIn: user),
        remote: remote,
      ),
    );
    await settle(tester, () => remote.rows('notes').isNotEmpty);
    await settle(tester, () => false);
    expect(remote.liveListeners.single.$1, user.id);
    expect(remote.liveListeners.single.$2, contains('notes'));

    // The other device uploads a newer title.
    final row = remote.rows('notes').single;
    final later = DateTime.parse(row['updated_at']! as String)
        .add(const Duration(minutes: 1));
    await tester.runAsync(
      () => remote.upsert('notes', [
        {
          ...row,
          'title': 'Telefondan',
          'updated_at': FakeSyncRemote.pgTime(later),
        },
      ]),
    );
    remote.announceChange();
    await tester.pump(SyncController.liveDebounce + const Duration(seconds: 1));

    String? title;
    for (var i = 0; i < 100 && title != 'Telefondan'; i++) {
      await tester.runAsync(() async {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        title = (await deps.db.select(deps.db.notes).getSingle()).title;
      });
      await tester.pump();
    }
    expect(title, 'Telefondan');
  });

  testWidgets('guest: no sync, no status', (tester) async {
    final remote = FakeSyncRemote();
    await openSettings(
      tester,
      TestDeps(auth: FakeAuthRepository(), remote: remote),
    );
    await settle(tester, () => false);

    expect(remote.upsertCalls, 0);
    expect(find.byKey(AccountSection.syncNowKey), findsNothing);
    expect(remote.liveListeners, isEmpty);
  });
}
