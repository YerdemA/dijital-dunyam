import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/features/auth/domain/auth.dart';
import 'package:dijital_dunyam/features/auth/presentation/account_section.dart';
import 'package:dijital_dunyam/features/auth/presentation/auth_page.dart';
import 'package:dijital_dunyam/features/onboarding/presentation/welcome_page.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const size = Size(400, 900);

  Future<TestDeps> openSettings(WidgetTester tester, TestDeps deps) async {
    final d = await tester.pumpAppAt(size, deps: deps);
    await tester.tap(find.byTooltip(l10n.settingsTitle));
    await tester.pumpAndSettle();
    return d;
  }

  Future<void> openSignIn(WidgetTester tester, TestDeps deps) async {
    await openSettings(tester, deps);
    await tester.tap(find.byKey(AccountSection.signInKey));
    await tester.pumpAndSettle();
    expect(find.byType(AuthPage), findsOneWidget);
  }

  Future<void> fill(WidgetTester tester, String email, String password) async {
    await tester.enterText(find.byKey(AuthPage.emailKey), email);
    await tester.enterText(find.byKey(AuthPage.passwordKey), password);
    await tester.tap(find.byKey(AuthPage.submitKey));
    await tester.pumpAndSettle();
  }

  testWidgets('without a cloud there is no account section', (tester) async {
    await openSettings(tester, TestDeps());
    expect(find.text(l10n.accountSectionTitle), findsNothing);
    expect(find.byKey(AccountSection.signInKey), findsNothing);
  });

  testWidgets('sign in: validates, reports wrong password, then succeeds', (
    tester,
  ) async {
    final auth = FakeAuthRepository()..accounts['a@b.co'] = 'abc12345';
    await openSignIn(tester, TestDeps(auth: auth));

    await fill(tester, 'not-an-email', '');
    expect(find.text(l10n.authEmailInvalid), findsOneWidget);
    expect(find.text(l10n.authPasswordEmpty), findsOneWidget);
    expect(auth.calls, isEmpty);

    await fill(tester, 'a@b.co', 'wrong123');
    expect(find.text(l10n.authErrorInvalidCredentials), findsOneWidget);
    expect(find.byType(AuthPage), findsOneWidget);

    await fill(tester, ' a@b.co ', 'abc12345');
    expect(find.byType(AuthPage), findsNothing);
    expect(find.text(l10n.authSignedIn), findsOneWidget);
    expect(find.text('a@b.co'), findsOneWidget);
    expect(find.byKey(AccountSection.signOutKey), findsOneWidget);
  });

  testWidgets('sign up checks the password rule and shows server errors', (
    tester,
  ) async {
    final auth = FakeAuthRepository()..accounts['taken@b.co'] = 'abc12345';
    await openSignIn(tester, TestDeps(auth: auth));
    await tester.tap(find.text(l10n.authSignUpTitle).first);
    await tester.pumpAndSettle();
    expect(find.text(l10n.authPasswordHelper), findsOneWidget);

    await fill(tester, 'new@b.co', 'abcdefgh');
    expect(find.text(l10n.authPasswordWeak), findsOneWidget);
    expect(auth.calls, isEmpty);

    await fill(tester, 'taken@b.co', 'abc12345');
    expect(find.text(l10n.authErrorEmailInUse), findsOneWidget);

    auth.nextFailure = AuthFailure.network;
    await fill(tester, 'new@b.co', 'abc12345');
    expect(find.text(l10n.authErrorNetwork), findsOneWidget);

    await fill(tester, 'new@b.co', 'abc12345');
    expect(find.text(l10n.authSignedUp), findsOneWidget);
    expect(auth.accounts, contains('new@b.co'));
  });

  testWidgets('sign out keeps the data and shows the sign-in tile again', (
    tester,
  ) async {
    final auth = FakeAuthRepository(
      signedIn: const AuthUser(id: 'u1', email: 'a@b.co'),
    );
    await openSettings(tester, TestDeps(auth: auth));
    expect(find.text('a@b.co'), findsOneWidget);

    await tester.tap(find.byKey(AccountSection.signOutKey));
    await tester.pumpAndSettle();

    expect(auth.calls, ['signOut']);
    expect(find.text(l10n.accountSignedOut), findsOneWidget);
    expect(find.byKey(AccountSection.signInKey), findsOneWidget);
  });

  testWidgets('signing in gives guest rows to the account', (tester) async {
    final deps = TestDeps(
      auth: FakeAuthRepository()..accounts['a@b.co'] = 'abc12345',
    );
    await tester.runAsync(
      () => deps.db
          .into(deps.db.notes)
          .insert(NotesCompanion.insert(title: const Value('Misafir'))),
    );
    await openSignIn(tester, deps);
    await fill(tester, 'a@b.co', 'abc12345');

    List<NoteRow>? notes;
    for (var i = 0; i < 50; i++) {
      notes = await tester.runAsync(() => deps.db.select(deps.db.notes).get());
      if (notes!.single.userId != null) break;
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
    }
    expect(notes!.single.userId, FakeAuthRepository.idFor('a@b.co'));
    expect(notes.single.isDirty, isTrue);
  });

  group('first launch', () {
    Future<TestDeps> lastPage(
      WidgetTester tester, {
      FakeAuthRepository? auth,
    }) async {
      final deps = TestDeps(
        auth: auth,
        settings: InMemorySettingsRepository(onboardingDone: false),
      );
      final d = await tester.pumpAppAt(size, deps: deps);
      for (var i = 0; i < WelcomePage.pageCount - 1; i++) {
        await tester.tap(find.byKey(WelcomePage.nextKey));
        await tester.pumpAndSettle();
      }
      return d;
    }

    testWidgets('last page offers sign in with a cloud', (tester) async {
      final deps = await lastPage(tester, auth: FakeAuthRepository());

      await tester.tap(find.byKey(WelcomePage.signInKey));
      await tester.pumpAndSettle();

      expect(find.byType(AuthPage), findsOneWidget);
      // Closing it (signed in or not) opens the app.
      await tester.tap(find.byType(BackButton));
      await tester.pumpAndSettle();
      expect(find.byType(WelcomePage), findsNothing);
      expect(find.byType(AuthPage), findsNothing);
      expect(deps.settings.flags[SettingsFlag.onboardingDone], isTrue);
    });

    testWidgets('signing in from the last page opens the app', (tester) async {
      final auth = FakeAuthRepository()..accounts['a@b.co'] = 'abc12345';
      final deps = await lastPage(tester, auth: auth);
      await tester.tap(find.byKey(WelcomePage.signInKey));
      await tester.pumpAndSettle();

      await fill(tester, 'a@b.co', 'abc12345');

      expect(find.byType(WelcomePage), findsNothing);
      expect(find.text(l10n.authSignedIn), findsOneWidget);
      expect(deps.settings.flags[SettingsFlag.onboardingDone], isTrue);
    });

    testWidgets('no sign in without a cloud', (tester) async {
      await lastPage(tester);
      expect(find.byKey(WelcomePage.signInKey), findsNothing);
      expect(find.text(l10n.welcomeSignIn), findsNothing);
    });
  });
}
