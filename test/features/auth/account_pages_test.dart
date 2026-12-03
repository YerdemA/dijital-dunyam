import 'dart:async';

import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/features/auth/domain/auth.dart';
import 'package:dijital_dunyam/features/auth/presentation/account_section.dart';
import 'package:dijital_dunyam/features/auth/presentation/auth_page.dart';
import 'package:dijital_dunyam/features/auth/presentation/foreign_data_dialog.dart';
import 'package:dijital_dunyam/features/onboarding/presentation/welcome_page.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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

  group('Google', () {
    testWidgets('hidden unless set up for this build', (tester) async {
      await openSignIn(tester, TestDeps(auth: FakeAuthRepository()));
      expect(find.byKey(AuthPage.googleKey), findsNothing);
    });

    testWidgets('one tap signs in and closes the page', (tester) async {
      final auth = FakeAuthRepository()..google = true;
      await openSignIn(tester, TestDeps(auth: auth));
      await tester.tap(find.byKey(AuthPage.googleKey));
      await tester.pumpAndSettle();

      expect(auth.calls, ['google']);
      expect(find.byType(AuthPage), findsNothing);
      expect(find.text(l10n.authSignedIn), findsOneWidget);
      expect(find.text('google@ornek.com'), findsOneWidget);
    });

    testWidgets('desktop: waits for the browser; cancel shows no error', (
      tester,
    ) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.windows;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      final auth = FakeAuthRepository()
        ..google = true
        ..gate = Completer<void>();
      await openSignIn(tester, TestDeps(auth: auth));
      await tester.tap(find.byKey(AuthPage.googleKey));
      await tester.pump();
      expect(find.text(l10n.authGoogleInBrowser), findsOneWidget);

      await tester.tap(find.byKey(AuthPage.cancelGoogleKey));
      await tester.pumpAndSettle();
      expect(auth.calls, ['google', 'cancelGoogle']);
      expect(find.text(l10n.authGoogleInBrowser), findsNothing);
      expect(find.text(l10n.authErrorUnknown), findsNothing);
      expect(find.byType(AuthPage), findsOneWidget);
      // Ready for another try.
      expect(
        tester.widget<OutlinedButton>(find.byKey(AuthPage.googleKey)).enabled,
        isTrue,
      );
      debugDefaultTargetPlatformOverride = null;
    });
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

  group('emailed codes', () {
    Future<void> submitCode(WidgetTester tester, String code) async {
      await tester.enterText(find.byKey(AuthPage.codeKey), code);
      await tester.tap(find.byKey(AuthPage.submitKey));
      await tester.pumpAndSettle();
    }

    testWidgets('sign up asks for the code, then signs in', (tester) async {
      final auth = FakeAuthRepository()..confirmations = true;
      await openSignIn(tester, TestDeps(auth: auth));
      await tester.tap(find.text(l10n.authSignUpTitle).first);
      await tester.pumpAndSettle();
      await fill(tester, 'new@b.co', 'abc12345');

      expect(find.text(l10n.authVerifyBody('new@b.co')), findsOneWidget);
      expect(auth.mails, ['signup new@b.co']);
      expect(auth.currentUser, isNull);

      await submitCode(tester, '12');
      expect(find.text(l10n.authCodeInvalid), findsOneWidget);
      await submitCode(tester, '999999');
      expect(find.text(l10n.authErrorInvalidCode), findsOneWidget);

      await tester.tap(find.byKey(AuthPage.resendKey));
      await tester.pumpAndSettle();
      expect(find.text(l10n.authCodeResent), findsOneWidget);
      expect(auth.mails, hasLength(2));

      await submitCode(tester, FakeAuthRepository.code);
      expect(find.byType(AuthPage), findsNothing);
      expect(auth.currentUser?.email, 'new@b.co');
      expect(find.byKey(AccountSection.signOutKey), findsOneWidget);
    });

    testWidgets('signing in before confirming sends a fresh code', (
      tester,
    ) async {
      final auth = FakeAuthRepository()
        ..accounts['a@b.co'] = 'abc12345'
        ..unconfirmed.add('a@b.co');
      await openSignIn(tester, TestDeps(auth: auth));
      await fill(tester, 'a@b.co', 'abc12345');

      expect(find.text(l10n.authVerifyBody('a@b.co')), findsOneWidget);
      expect(auth.mails, ['signup a@b.co']);
      await submitCode(tester, FakeAuthRepository.code);
      expect(auth.currentUser?.email, 'a@b.co');
    });

    testWidgets('forgotten password: code + new password', (tester) async {
      final auth = FakeAuthRepository()..accounts['a@b.co'] = 'abc12345';
      await openSignIn(tester, TestDeps(auth: auth));
      await tester.enterText(find.byKey(AuthPage.emailKey), 'a@b.co');
      await tester.tap(find.byKey(AuthPage.forgotKey));
      await tester.pumpAndSettle();
      expect(find.text(l10n.authResetIntro), findsOneWidget);
      expect(find.byKey(AuthPage.passwordKey), findsNothing);

      await tester.tap(find.byKey(AuthPage.submitKey));
      await tester.pumpAndSettle();
      expect(auth.mails, ['recovery a@b.co']);
      expect(find.text(l10n.authResetBody('a@b.co')), findsOneWidget);

      Future<void> reset(String password) async {
        await tester.enterText(
          find.byKey(AuthPage.codeKey),
          FakeAuthRepository.code,
        );
        await tester.enterText(find.byKey(AuthPage.newPasswordKey), password);
        await tester.tap(find.byKey(AuthPage.submitKey));
        await tester.pumpAndSettle();
      }

      await reset('short');
      expect(find.text(l10n.authPasswordWeak), findsOneWidget);
      await reset('abc12345');
      expect(find.text(l10n.authErrorSamePassword), findsOneWidget);
      await reset('yeni12345');
      expect(find.byType(AuthPage), findsNothing);
      expect(find.text(l10n.authPasswordChanged), findsOneWidget);
      expect(auth.accounts['a@b.co'], 'yeni12345');
    });

    testWidgets('"change email" goes back to the form', (tester) async {
      final auth = FakeAuthRepository();
      await openSignIn(tester, TestDeps(auth: auth));
      await tester.tap(find.byKey(AuthPage.forgotKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(AuthPage.backKey));
      await tester.pumpAndSettle();
      expect(find.byKey(AuthPage.passwordKey), findsOneWidget);
      expect(find.byKey(AuthPage.modeKey), findsOneWidget);
    });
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

  group('another account left data here', () {
    /// Real database work under the fake clock: let it run, then pump.
    Future<void> waitFor(WidgetTester tester, bool Function() done) async {
      for (var i = 0; i < 100 && !done(); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<TestDeps> signInOver(WidgetTester tester) async {
      final deps = TestDeps(
        auth: FakeAuthRepository()..accounts['a@b.co'] = 'abc12345',
      );
      await tester.runAsync(
        () => deps.db
            .into(deps.db.notes)
            .insert(
              NotesCompanion.insert(
                title: const Value('Eski hesap'),
                userId: const Value('someone-else'),
              ),
            ),
      );
      await openSignIn(tester, deps);
      await tester.enterText(find.byKey(AuthPage.emailKey), 'a@b.co');
      await tester.enterText(find.byKey(AuthPage.passwordKey), 'abc12345');
      await tester.tap(find.byKey(AuthPage.submitKey));
      await waitFor(
        tester,
        () => find.text(l10n.foreignDataTitle).evaluate().isNotEmpty,
      );
      expect(find.text(l10n.foreignDataTitle), findsOneWidget);
      return deps;
    }

    Future<List<NoteRow>> notes(WidgetTester tester, TestDeps deps) async =>
        (await tester.runAsync(() => deps.db.select(deps.db.notes).get()))!;

    testWidgets('the user moves it to the new account', (tester) async {
      final deps = await signInOver(tester);
      await tester.tap(find.byKey(ForeignDataKeys.move));
      await waitFor(tester, () => find.byType(AuthPage).evaluate().isEmpty);

      final rows = await notes(tester, deps);
      expect(rows.single.userId, FakeAuthRepository.idFor('a@b.co'));
      expect(find.byType(AuthPage), findsNothing);
      expect(find.byKey(ForeignDataKeys.tile), findsNothing);
    });

    testWidgets('the user removes it from this device', (tester) async {
      final deps = await signInOver(tester);
      await tester.tap(find.byKey(ForeignDataKeys.remove));
      await waitFor(tester, () => find.byType(AuthPage).evaluate().isEmpty);

      expect(await notes(tester, deps), isEmpty);
      expect(find.text(l10n.foreignDataRemoved), findsOneWidget);
    });
  });

  group('delete account', () {
    const user = AuthUser(id: 'u1', email: 'a@b.co');

    Future<TestDeps> openDelete(WidgetTester tester) async {
      final deps = TestDeps(auth: FakeAuthRepository(signedIn: user));
      await tester.runAsync(
        () => deps.db
            .into(deps.db.notes)
            .insert(
              NotesCompanion.insert(
                title: const Value('Market'),
                userId: const Value('u1'),
              ),
            ),
      );
      await openSettings(tester, deps);
      await tester.ensureVisible(find.byKey(AccountSection.deleteKey));
      await tester.tap(find.byKey(AccountSection.deleteKey));
      await tester.pumpAndSettle();
      expect(find.text(l10n.accountDeleteTitle), findsOneWidget);
      return deps;
    }

    Future<void> settle(WidgetTester tester) async {
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump(const Duration(milliseconds: 100));
      }
    }

    testWidgets('keeps device data as guest data by default', (tester) async {
      final deps = await openDelete(tester);
      await tester.tap(find.byKey(AccountSection.deleteConfirmKey));
      await settle(tester);

      expect(deps.auth!.deleted, ['u1']);
      final notes = await tester.runAsync(
        () => deps.db.select(deps.db.notes).get(),
      );
      expect(notes!.single.userId, isNull);
      expect(find.text(l10n.accountDeleted), findsOneWidget);
      expect(find.byKey(AccountSection.signInKey), findsOneWidget);
    });

    testWidgets('can wipe this device too', (tester) async {
      final deps = await openDelete(tester);
      deps.covers.files['kapak.png'] = Uint8List(1);
      await tester.tap(find.byKey(AccountSection.deleteWipeKey));
      await tester.pump();
      await tester.tap(find.byKey(AccountSection.deleteConfirmKey));
      await settle(tester);

      final notes = await tester.runAsync(
        () => deps.db.select(deps.db.notes).get(),
      );
      expect(notes, isEmpty);
      expect(deps.covers.files, isEmpty);
    });

    testWidgets('cancel deletes nothing; a failure is reported', (
      tester,
    ) async {
      final deps = await openDelete(tester);
      await tester.tap(find.text(l10n.cancel));
      await tester.pumpAndSettle();
      expect(deps.auth!.deleted, isEmpty);

      deps.auth!.nextFailure = AuthFailure.network;
      await tester.tap(find.byKey(AccountSection.deleteKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(AccountSection.deleteConfirmKey));
      await settle(tester);
      expect(deps.auth!.deleted, isEmpty);
      expect(find.text(l10n.accountDeleteFailed), findsOneWidget);
    });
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
