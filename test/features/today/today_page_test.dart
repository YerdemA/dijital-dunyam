import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/features/birthdays/data/drift_person_repository.dart';
import 'package:dijital_dunyam/features/calendar/data/drift_event_repository.dart';
import 'package:dijital_dunyam/features/notes/data/drift_note_repository.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/routines/data/drift_routine_repository.dart';
import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:dijital_dunyam/features/today/presentation/today_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const phone = Size(400, 860);
  const desktop = Size(1400, 900);

  // Wednesday 2 December 2026, 10:00 (device zone is UTC in tests).
  final now = DateTime.utc(2026, 12, 2, 10);
  final today = DateTime.utc(2026, 12, 2);

  void todayTest(
    String description,
    Future<void> Function(WidgetTester tester) body,
  ) {
    testWidgets(
      description,
      (tester) => withClock(Clock.fixed(now), () => body(tester)),
    );
  }

  /// Seeds a routine, an event, birthdays and notes into [deps].
  Future<({Routine routine, Note pinned})> seed(
    WidgetTester tester,
    TestDeps deps,
  ) async => (await tester.runAsync(() async {
    final routine = await DriftRoutineRepository(deps.db)
        .createRoutine(name: 'Su iç', startDate: today, remind: false);
    // Starts tomorrow: not due today, so not on Today.
    await DriftRoutineRepository(deps.db).createRoutine(
      name: 'Yarınki',
      startDate: DateTime.utc(2026, 12, 3),
      remind: false,
    );
    final events = DriftEventRepository(deps.db);
    await events.createEvent(
      title: 'Dişçi',
      allDay: false,
      start: DateTime.utc(2026, 12, 2, 14),
      end: DateTime.utc(2026, 12, 2, 15),
    );
    await events.createEvent(
      title: 'Gelecek hafta',
      allDay: false,
      start: DateTime.utc(2026, 12, 9, 14),
      end: DateTime.utc(2026, 12, 9, 15),
    );
    final people = DriftPersonRepository(deps.db);
    await people.createPerson(name: 'Ayşe', month: 12, day: 5, year: 1990);
    await people.createPerson(name: 'Deniz', month: 12, day: 30);
    final notes = DriftNoteRepository(deps.db);
    final pinned = await notes.createNote(
      title: 'Alışveriş',
      body: 'Süt\nEkmek',
      isPinned: true,
    );
    await notes.createNote(title: 'Sabitsiz');
    return (routine: routine, pinned: pinned);
  }))!;

  todayTest('empty: both shortcuts open their forms', (tester) async {
    await tester.pumpAppAt(phone);
    expect(find.text(l10n.emptyTodayMessage), findsOneWidget);

    await tester.tap(find.byKey(TodayPage.addRoutineKey));
    await tester.pumpAndSettle();
    expect(find.text(l10n.newRoutine), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(TodayPage.addEventKey));
    await tester.pumpAndSettle();
    expect(find.text(l10n.newEvent), findsOneWidget);
  });

  todayTest('shows only what concerns today and checks a routine off', (
    tester,
  ) async {
    final deps = TestDeps();
    final data = await seed(tester, deps);
    await tester.pumpAppAt(phone, deps: deps);

    expect(find.text('Su iç'), findsOneWidget);
    expect(find.text('Yarınki'), findsNothing);
    expect(find.text('Dişçi'), findsOneWidget);
    expect(find.text('Gelecek hafta'), findsNothing);
    expect(find.text('Ayşe'), findsOneWidget);
    expect(find.text('Deniz'), findsNothing, reason: '28 days away');
    expect(find.text(l10n.birthdayInDays(3)), findsOneWidget);
    expect(find.text('Alışveriş'), findsOneWidget);
    expect(find.text('Süt'), findsOneWidget);
    expect(find.text('Sabitsiz'), findsNothing);

    final progress = find.byKey(TodayPage.progressKey);
    expect(tester.widget<Text>(progress).data, l10n.routinesProgress(0, 1));
    final slot = RoutineSchedule.slots(data.routine).single;
    await tester.tap(find.byKey(TodayPage.checkKey(data.routine.id, slot)));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(progress).data, l10n.routinesProgress(1, 1));
    final checks = await tester.runAsync(
      DriftRoutineRepository(deps.db).getChecks,
    );
    expect(checks!.single.day, today);
  });

  todayTest('a pinned note opens in the editor and back returns to Today', (
    tester,
  ) async {
    final deps = TestDeps();
    final data = await seed(tester, deps);
    await tester.pumpAppAt(phone, deps: deps);

    await tester.ensureVisible(find.byKey(TodayPage.noteKey(data.pinned.id)));
    await tester.tap(find.byKey(TodayPage.noteKey(data.pinned.id)));
    await tester.pumpAndSettle();
    expect(find.byType(TodayPage), findsNothing);
    expect(find.text('Süt\nEkmek'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.byType(TodayPage), findsOneWidget);
    expect(find.text(l10n.todayPinnedNotes), findsOneWidget);
  });

  todayTest('wide window: birthdays and notes in a second column', (
    tester,
  ) async {
    final deps = TestDeps();
    await seed(tester, deps);
    await tester.pumpAppAt(desktop, deps: deps);

    final routines = tester.getTopLeft(find.byKey(TodayPage.routinesKey));
    final events = tester.getTopLeft(find.byKey(TodayPage.eventsKey));
    final birthdays = tester.getTopLeft(find.byKey(TodayPage.birthdaysKey));
    final notes = tester.getTopLeft(find.byKey(TodayPage.notesKey));
    expect(events.dx, routines.dx);
    expect(events.dy, greaterThan(routines.dy));
    expect(birthdays.dx, greaterThan(routines.dx));
    expect(birthdays.dy, routines.dy);
    expect(notes.dx, birthdays.dx);
  });

  todayTest('phone: one column in order', (tester) async {
    final deps = TestDeps();
    await seed(tester, deps);
    await tester.pumpAppAt(phone, deps: deps);

    final order = [
      TodayPage.routinesKey,
      TodayPage.eventsKey,
      TodayPage.birthdaysKey,
      TodayPage.notesKey,
    ].map((k) => tester.getTopLeft(find.byKey(k)));
    expect(order.map((o) => o.dx).toSet(), hasLength(1));
    final ys = order.map((o) => o.dy).toList();
    expect(ys, [...ys]..sort());
  });

  testWidgets('on a holiday, Today says which one', (tester) async {
    await withClock(Clock.fixed(DateTime.utc(2026, 10, 29, 9)), () async {
      await tester.pumpAppAt(phone);
      await tester.pumpAndSettle();
      expect(find.byKey(TodayPage.holidayKey), findsOneWidget);
      expect(
        find.text(l10n.todayHoliday(l10n.holidayRepublic)),
        findsOneWidget,
      );
      expect(find.text(l10n.holidayOff), findsOneWidget);
    });
  });
}
