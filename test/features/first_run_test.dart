import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/layout/adaptive_scaffold.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_form_page.dart';
import 'package:dijital_dunyam/features/onboarding/presentation/welcome_page.dart';
import 'package:dijital_dunyam/features/routines/presentation/routine_form_page.dart';
import 'package:dijital_dunyam/features/today/presentation/today_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/fakes.dart';
import '../helpers/pump_app.dart';

/// Faz 5 "done" criterion: a new user adds a routine and an event within
/// two minutes. Here: the whole path from a fresh install, counting taps.
void main() {
  final l10n = AppLocalizationsTr();

  testWidgets(
    'fresh install → introduction → a routine and an event in 8 taps',
    (tester) => withClock(Clock.fixed(DateTime.utc(2026, 12, 2, 10)), () async {
      var taps = 0;
      Future<void> tap(Finder finder) async {
        taps++;
        await tester.tap(finder);
        await tester.pumpAndSettle();
      }

      final deps = TestDeps(
        settings: InMemorySettingsRepository(onboardingDone: false),
      );
      await tester.pumpAppAt(const Size(400, 860), deps: deps);

      // Introduction, read to the end.
      await tap(find.byKey(WelcomePage.nextKey));
      await tap(find.byKey(WelcomePage.nextKey));
      await tap(find.byKey(WelcomePage.nextKey));
      expect(find.text(l10n.emptyTodayMessage), findsOneWidget);

      // A routine, straight from the empty Today screen.
      await tap(find.byKey(TodayPage.addRoutineKey));
      await tester.enterText(find.byKey(RoutineFormPage.nameKey), 'Su iç');
      await tap(find.byKey(RoutineFormPage.saveKey));
      expect(find.byType(TodayPage), findsOneWidget);
      expect(find.text('Su iç'), findsOneWidget);

      // An event through quick add (Today is no longer empty).
      await tap(find.byKey(AdaptiveScaffold.fabKey));
      await tap(find.text(l10n.quickAddEvent));
      await tester.enterText(find.byKey(EventFormPage.titleKey), 'Dişçi');
      await tap(find.byKey(EventFormPage.saveKey));

      expect(find.byType(TodayPage), findsOneWidget);
      expect(find.byKey(TodayPage.routinesKey), findsOneWidget);
      expect(find.byKey(TodayPage.eventsKey), findsOneWidget);
      expect(find.text('Dişçi'), findsOneWidget);
      expect(find.text('11:00 – 12:00'), findsOneWidget);
      expect(taps, 8);
    }),
  );
}
