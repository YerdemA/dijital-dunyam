import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/notifications/notification_scheduler.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_page.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_form_page.dart';
import 'package:dijital_dunyam/features/notes/data/drift_note_repository.dart';
import 'package:dijital_dunyam/features/onboarding/presentation/welcome_page.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';
import 'package:dijital_dunyam/features/today/presentation/today_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const phone = Size(400, 860);
  const desktop = Size(1400, 900);

  TestDeps firstLaunch() =>
      TestDeps(settings: InMemorySettingsRepository(onboardingDone: false));

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  group('introduction', () {
    testWidgets('first launch: three pages, then "Başla" opens Today', (
      tester,
    ) async {
      final deps = firstLaunch();
      await tester.pumpAppAt(phone, deps: deps);
      expect(find.byType(WelcomePage), findsOneWidget);
      expect(find.byType(TodayPage), findsNothing);
      expect(find.text(l10n.welcomeTitle1), findsOneWidget);
      expect(find.text(l10n.welcomeNext), findsOneWidget);

      await tapKey(tester, WelcomePage.nextKey);
      expect(find.text(l10n.welcomeTitle2), findsOneWidget);
      await tapKey(tester, WelcomePage.nextKey);
      expect(find.text(l10n.welcomeTitle3), findsOneWidget);
      expect(find.text(l10n.welcomeStart), findsOneWidget);
      final skip = tester.widget<TextButton>(find.byKey(WelcomePage.skipKey));
      expect(skip.onPressed, isNull, reason: 'no "Atla" on the last page');

      await tapKey(tester, WelcomePage.nextKey);
      expect(find.byType(WelcomePage), findsNothing);
      expect(find.byType(TodayPage), findsOneWidget);
      expect(deps.settings.flags[SettingsFlag.onboardingDone], isTrue);
    });

    testWidgets('swiping moves between pages', (tester) async {
      await tester.pumpAppAt(phone, deps: firstLaunch());
      await tester.fling(
        find.byKey(WelcomePage.pageKey(0)),
        const Offset(-300, 0),
        1000,
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.welcomeTitle2), findsOneWidget);
    });

    testWidgets('"Atla" skips to Today and is remembered', (tester) async {
      final deps = firstLaunch();
      await tester.pumpAppAt(phone, deps: deps);
      await tapKey(tester, WelcomePage.skipKey);
      expect(find.byType(TodayPage), findsOneWidget);
      expect(deps.settings.flags[SettingsFlag.onboardingDone], isTrue);
    });

    testWidgets('keyboard: → next, ← back, Esc skips', (tester) async {
      final deps = firstLaunch();
      await tester.pumpAppAt(desktop, deps: deps);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(find.text(l10n.welcomeTitle2), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pumpAndSettle();
      expect(find.text(l10n.welcomeTitle1), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(TodayPage), findsOneWidget);
    });

    testWidgets('an install that already has data skips it', (tester) async {
      final deps = firstLaunch();
      await tester.runAsync(
        () => DriftNoteRepository(deps.db).createNote(title: 'Eski not'),
      );
      await tester.pumpAppAt(phone, deps: deps);
      expect(find.byType(WelcomePage), findsNothing);
      expect(find.byType(TodayPage), findsOneWidget);
      expect(deps.settings.flags[SettingsFlag.onboardingDone], isTrue);
    });

    testWidgets('done earlier: opens on Today', (tester) async {
      await tester.pumpAppAt(phone);
      expect(find.byType(WelcomePage), findsNothing);
      expect(find.byType(TodayPage), findsOneWidget);
    });
  });

  group('notification permission after the first reminder', () {
    final now = DateTime.utc(2026, 12, 2, 10);

    Future<void> addEvent(WidgetTester tester, String title) async {
      await tapKey(tester, CalendarPage.newEventKey);
      await tester.enterText(find.byKey(EventFormPage.titleKey), title);
      await tapKey(tester, EventFormPage.saveKey);
    }

    testWidgets('asked once, explained first', (tester) async {
      await withClock(Clock.fixed(now), () async {
        final deps = TestDeps(
          scheduler: FakeNotificationScheduler(
            permissionState: NotificationPermission.denied,
            grantOnRequest: false,
          ),
        );
        await tester.pumpAppAt(phone, deps: deps);
        await tester.tap(find.text(l10n.navCalendar));
        await tester.pumpAndSettle();

        await addEvent(tester, 'Dişçi');
        expect(find.text(l10n.permissionSheetTitle), findsOneWidget);
        await tester.tap(find.text(l10n.permissionSheetLater));
        await tester.pumpAndSettle();
        expect(find.byType(EventFormPage), findsNothing, reason: 'closed');
        expect(deps.scheduler.permissionRequests, 0);
        expect(deps.settings.flags[SettingsFlag.notificationPromptShown], true);

        await addEvent(tester, 'Toplantı');
        expect(find.text(l10n.permissionSheetTitle), findsNothing);
        expect(find.byType(EventFormPage), findsNothing);
      });
    });

    testWidgets('"İzin ver" shows the system prompt', (tester) async {
      await withClock(Clock.fixed(now), () async {
        final deps = TestDeps(
          scheduler: FakeNotificationScheduler(
            permissionState: NotificationPermission.denied,
          ),
        );
        await tester.pumpAppAt(phone, deps: deps);
        await tester.tap(find.text(l10n.navCalendar));
        await tester.pumpAndSettle();

        await addEvent(tester, 'Dişçi');
        await tester.tap(find.text(l10n.grantPermission));
        await tester.pumpAndSettle();
        expect(deps.scheduler.permissionRequests, 1);
        expect(find.byType(EventFormPage), findsNothing);
      });
    });

    testWidgets('not asked when already allowed', (tester) async {
      await withClock(Clock.fixed(now), () async {
        final deps = TestDeps();
        await tester.pumpAppAt(phone, deps: deps);
        await tester.tap(find.text(l10n.navCalendar));
        await tester.pumpAndSettle();
        await addEvent(tester, 'Dişçi');
        expect(find.text(l10n.permissionSheetTitle), findsNothing);
        expect(deps.settings.flags[SettingsFlag.notificationPromptShown], null);
      });
    });
  });
}
