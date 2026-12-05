import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/layout/adaptive_scaffold.dart';
import 'package:dijital_dunyam/features/routines/data/drift_routine_repository.dart';
import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:dijital_dunyam/features/routines/presentation/routine_form_page.dart';
import 'package:dijital_dunyam/features/routines/presentation/routines_page.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const phone = Size(400, 860);

  // Wednesday 2 December 2026.
  final now = DateTime.utc(2026, 12, 2, 10);
  final today = DateTime.utc(2026, 12, 2);
  DateTime day(int d) => DateTime.utc(2026, 12, d);

  void routinesTest(
    String description,
    Future<void> Function(WidgetTester tester) body,
  ) {
    testWidgets(
      description,
      (tester) => withClock(Clock.fixed(now), () => body(tester)),
    );
  }

  Future<DriftRoutineRepository> open(
    WidgetTester tester, {
    Future<void> Function(DriftRoutineRepository repo)? seed,
  }) async {
    final deps = TestDeps();
    final repo = DriftRoutineRepository(deps.db);
    if (seed != null) await tester.runAsync(() => seed(repo));
    await tester.pumpAppAt(phone, deps: deps);
    await tester.tap(find.text(l10n.navRoutines));
    await tester.pumpAndSettle();
    return repo;
  }

  Future<List<Routine>> routines(
    WidgetTester tester,
    DriftRoutineRepository repo,
  ) async => (await tester.runAsync(repo.getRoutines))!;

  Future<List<RoutineCheck>> checks(
    WidgetTester tester,
    DriftRoutineRepository repo,
  ) async => (await tester.runAsync(repo.getChecks))!;

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }

  Finder inCard(String id, Finder finder) => find.descendant(
    of: find.byKey(RoutinesPage.cardKey(id)),
    matching: finder,
  );

  routinesTest('empty state → untimed routine → check it off', (tester) async {
    final repo = await open(tester);
    expect(find.text(l10n.emptyRoutinesMessage), findsOneWidget);

    await tester.tap(find.text(l10n.emptyAddFirst));
    await tester.pumpAndSettle();
    expect(find.text(l10n.newRoutine), findsOneWidget);
    await tester.enterText(find.byKey(RoutineFormPage.nameKey), 'Su iç');
    await tapKey(tester, RoutineFormPage.iconKey(RoutineIcon.water));
    await tapKey(tester, RoutineFormPage.colorKey(RoutineColor.blue));
    await back(tester);

    final r = (await routines(tester, repo)).single;
    expect(r.name, 'Su iç');
    expect(r.frequency, RoutineFrequency.daily);
    expect(r.times, isEmpty);
    expect(r.startDate, today);
    expect(r.icon, RoutineIcon.water);
    expect(r.color, RoutineColor.blue);

    expect(find.text(l10n.routinesToday('2 Aralık Çarşamba')), findsOneWidget);
    expect(find.text('0/1'), findsOneWidget);
    await tester.tap(find.byKey(RoutinesPage.checkKey(r.id, -1)));
    await tester.pumpAndSettle();
    final c = (await checks(tester, repo)).single;
    expect((c.day, c.slot, c.completedAt), (today, -1, now));
    expect(find.text('1/1'), findsOneWidget);
    expect(find.text(l10n.routinesAllDone), findsOneWidget);
    expect(inCard(r.id, find.text('1 gün seri')), findsOneWidget);

    // Unchecking takes it back.
    await tester.tap(find.byKey(RoutinesPage.checkKey(r.id, -1)));
    await tester.pumpAndSettle();
    expect(find.text('0/1'), findsOneWidget);
    expect((await checks(tester, repo)).single.completedAt, isNull);
  });

  routinesTest('times are checked one by one; streak counts history', (
    tester,
  ) async {
    late Routine r;
    final repo = await open(
      tester,
      seed: (repo) async {
        r = await repo.createRoutine(
          name: 'İlaç',
          startDate: day(1).subtract(const Duration(days: 9)),
          times: [1200, 480],
        );
        for (final d in [day(1), DateTime.utc(2026, 11, 30)]) {
          await repo.setDone(r.id, d, 480, done: true);
          await repo.setDone(r.id, d, 1200, done: true);
        }
      },
    );
    expect(inCard(r.id, find.text('Her gün · 08:00, 20:00')), findsOneWidget);
    expect(inCard(r.id, find.text('2 gün seri')), findsOneWidget);
    expect(find.text('0/2'), findsOneWidget);

    await tester.tap(find.byKey(RoutinesPage.checkKey(r.id, 480)));
    await tester.pumpAndSettle();
    expect(find.text('1/2'), findsOneWidget);
    expect(inCard(r.id, find.text('2 gün seri')), findsOneWidget);
    await tester.tap(find.byKey(RoutinesPage.checkKey(r.id, 1200)));
    await tester.pumpAndSettle();
    expect(find.text('2/2'), findsOneWidget);
    expect(inCard(r.id, find.text('3 gün seri')), findsOneWidget);
    final todays = (await checks(tester, repo)).where((c) => c.day == today);
    expect(todays.map((c) => c.slot), unorderedEquals([480, 1200]));
  });

  routinesTest('due ones by time, untimed last; others in their own section', (
    tester,
  ) async {
    await open(
      tester,
      seed: (repo) async {
        await repo.createRoutine(
          name: 'Akşam',
          startDate: today,
          times: [1200],
        );
        await repo.createRoutine(name: 'Saatsiz', startDate: today);
        await repo.createRoutine(name: 'Sabah', startDate: today, times: [480]);
        await repo.createRoutine(
          name: 'Pazartesi',
          startDate: today,
          frequency: RoutineFrequency.weekdays,
          weekdays: [DateTime.monday],
        );
      },
    );
    double y(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(y('Sabah'), lessThan(y('Akşam')));
    expect(y('Akşam'), lessThan(y('Saatsiz')));
    expect(y('Saatsiz'), lessThan(y(l10n.routinesNotToday)));
    await tester.scrollUntilVisible(find.text('Pazartesi'), 200);
    expect(y(l10n.routinesNotToday), lessThan(y('Pazartesi')));
    expect(find.text('0/3'), findsOneWidget);
    expect(
      find.descendant(
        of: find.ancestor(
          of: find.text('Pazartesi'),
          matching: find.byType(Card),
        ),
        matching: find.byIcon(Icons.radio_button_unchecked),
      ),
      findsNothing,
      reason: 'nothing to check on a day it is not due',
    );
  });

  routinesTest('weekdays need a day; a time is added with the picker', (
    tester,
  ) async {
    final repo = await open(tester);
    await tapKey(tester, RoutinesPage.newRoutineKey);
    await tester.enterText(find.byKey(RoutineFormPage.nameKey), 'Spor');
    await tapKey(
      tester,
      RoutineFormPage.frequencyKey(RoutineFrequency.weekdays),
    );
    await back(tester);
    expect(find.text(l10n.routineWeekdaysRequired), findsOneWidget);
    expect(find.text(l10n.newRoutine), findsOneWidget, reason: 'still open');
    expect(await routines(tester, repo), isEmpty);

    await tapKey(tester, RoutineFormPage.weekdayKey(DateTime.monday));
    await tapKey(tester, RoutineFormPage.weekdayKey(DateTime.thursday));
    expect(
      tester
          .widget<SwitchListTile>(find.byKey(RoutineFormPage.remindKey))
          .onChanged,
      isNull,
      reason: 'no times, nothing to remind',
    );
    await tapKey(tester, RoutineFormPage.addTimeKey);
    final ok = MaterialLocalizations.of(tester.element(find.byType(Dialog)))
        .okButtonLabel;
    await tester.tap(find.text(ok));
    await tester.pumpAndSettle();
    expect(find.byKey(RoutineFormPage.timeKey(480)), findsOneWidget);
    await tapKey(tester, RoutineFormPage.saveKey);

    final r = (await routines(tester, repo)).single;
    expect(r.frequency, RoutineFrequency.weekdays);
    expect(r.weekdays, [DateTime.monday, DateTime.thursday]);
    expect(r.times, [480]);
    expect(r.remind, isTrue);
    expect(find.text(l10n.routinesNotToday), findsOneWidget);
    expect(inCard(r.id, find.text('Pzt, Per · 08:00')), findsOneWidget);
  });

  routinesTest('every N days', (tester) async {
    final repo = await open(tester);
    await tapKey(tester, RoutinesPage.newRoutineKey);
    await tester.enterText(find.byKey(RoutineFormPage.nameKey), 'Sulama');
    await tapKey(
      tester,
      RoutineFormPage.frequencyKey(RoutineFrequency.interval),
    );
    expect(find.text('2 günde bir'), findsOneWidget);
    await tapKey(tester, RoutineFormPage.intervalUpKey);
    expect(find.text('3 günde bir'), findsOneWidget);
    await back(tester);
    final r = (await routines(tester, repo)).single;
    expect(
      (r.frequency, r.intervalDays, r.startDate),
      (RoutineFrequency.interval, 3, today),
    );
  });

  routinesTest('edit and delete from the form, with undo', (tester) async {
    late Routine r;
    final repo = await open(
      tester,
      seed: (repo) async => r = await repo.createRoutine(
        name: 'Kitap',
        startDate: today,
        times: [1320],
      ),
    );
    await tester.tap(find.text('Kitap'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.editRoutine), findsOneWidget);
    await tester.enterText(find.byKey(RoutineFormPage.nameKey), 'Kitap oku');
    await tester.tap(find.byTooltip(l10n.routineRemoveTime('22:00')));
    await tester.pumpAndSettle();
    await back(tester);
    final edited = (await routines(tester, repo)).single;
    expect(edited.name, 'Kitap oku');
    expect(edited.times, isEmpty);

    await tester.tap(find.text('Kitap oku'));
    await tester.pumpAndSettle();
    await tapKey(tester, RoutineFormPage.menuKey);
    await tapKey(tester, RoutineFormPage.deleteKey);
    expect(find.text(l10n.routineDeleted), findsOneWidget);
    expect(await routines(tester, repo), isEmpty);
    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(find.byKey(RoutinesPage.cardKey(r.id)), findsOneWidget);
  });

  routinesTest('right-click delete in the list', (tester) async {
    final repo = await open(
      tester,
      seed: (repo) => repo.createRoutine(name: 'Yürüyüş', startDate: today),
    );
    await tester.tap(find.text('Yürüyüş'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.routineDelete));
    await tester.pumpAndSettle();
    expect(await routines(tester, repo), isEmpty);
    expect(find.text(l10n.emptyRoutinesMessage), findsOneWidget);
    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(find.text('Yürüyüş'), findsOneWidget);
  });

  routinesTest('quick add "Rutin" opens a new routine', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(AdaptiveScaffold.fabKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.quickAddRoutine));
    await tester.pumpAndSettle();
    expect(find.byType(RoutineFormPage), findsOneWidget);
    expect(find.text(l10n.newRoutine), findsOneWidget);
  });

  routinesTest('a weekly goal from the form, with progress on the card', (
    tester,
  ) async {
    final repo = await open(tester);
    await tapKey(tester, RoutinesPage.newRoutineKey);
    await tester.enterText(find.byKey(RoutineFormPage.nameKey), 'Spor');
    await tapKey(
      tester,
      RoutineFormPage.frequencyKey(RoutineFrequency.timesPerWeek),
    );
    expect(find.text(l10n.routineTimesPerWeek(3)), findsOneWidget);
    await tapKey(tester, RoutineFormPage.goalUpKey);
    await tapKey(
      tester,
      RoutineFormPage.periodKey(RoutineFrequency.timesPerMonth),
    );
    expect(find.text(l10n.routineTimesPerMonth(4)), findsOneWidget);
    await tapKey(
      tester,
      RoutineFormPage.periodKey(RoutineFrequency.timesPerWeek),
    );
    await back(tester);
    final r = (await routines(tester, repo)).single;
    expect((r.frequency, r.intervalDays), (RoutineFrequency.timesPerWeek, 4));
    expect(find.text(l10n.routineGoalWeek(0, 4)), findsOneWidget);
    expect(find.text(l10n.routineTimesPerWeek(4)), findsOneWidget);
  });
}
