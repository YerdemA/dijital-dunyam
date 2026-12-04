import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/features/calendar/data/drift_event_repository.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/calendar/domain/recurrence_spec.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_page.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_view.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_actions.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_form_page.dart';
import 'package:dijital_dunyam/features/calendar/presentation/holidays_page.dart';
import 'package:dijital_dunyam/features/calendar/presentation/recurrence_sheet.dart';
import 'package:dijital_dunyam/features/calendar/presentation/time_grid.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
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

  /// Runs [body] with the clock fixed at [now].
  void calendarTest(
    String description,
    Future<void> Function(WidgetTester tester) body,
  ) {
    testWidgets(
      description,
      (tester) => withClock(Clock.fixed(now), () => body(tester)),
    );
  }

  Future<(TestDeps, DriftEventRepository)> openCalendar(
    WidgetTester tester, {
    Size size = phone,
    CalendarMode? mode,
    Future<void> Function(DriftEventRepository repo)? seed,
  }) async {
    final deps = TestDeps();
    deps.settings.calendarMode = mode?.name;
    final repo = DriftEventRepository(deps.db);
    if (seed != null) await tester.runAsync(() => seed(repo));
    await tester.pumpAppAt(size, deps: deps);
    await tester.tap(find.text(l10n.navCalendar));
    await tester.pumpAndSettle();
    return (deps, repo);
  }

  Future<Event> meeting(
    DriftEventRepository repo, {
    String title = 'Toplantı',
    DateTime? start,
    String? rrule,
  }) {
    final s = start ?? DateTime.utc(2026, 12, 10, 9);
    return repo.createEvent(
      title: title,
      allDay: false,
      start: s,
      end: s.add(const Duration(hours: 1)),
      rrule: rrule,
    );
  }

  Future<List<Event>> events(WidgetTester tester, DriftEventRepository repo) =>
      tester
          .runAsync(
            () => repo.getEventsBetween(DateTime.utc(2026), DateTime.utc(2028)),
          )
          .then((e) => e!);

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }

  String monthTitle(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(CalendarPage.monthTitleKey)).data!;

  calendarTest('month grid with dots, agenda of the selected day', (
    tester,
  ) async {
    late Event e;
    await openCalendar(tester, seed: (repo) async => e = await meeting(repo));
    expect(monthTitle(tester), 'Aralık 2026');
    expect(find.text('2 Aralık Çarşamba'), findsOneWidget);
    expect(find.text(l10n.calendarDayEmpty), findsOneWidget);

    await tapKey(tester, CalendarPage.dayKey(DateTime.utc(2026, 12, 10)));
    expect(find.text('10 Aralık Perşembe'), findsOneWidget);
    final entry = find.byKey(
      CalendarPage.entryKey(
        EventOccurrence(event: e, start: e.start, end: e.end),
      ),
    );
    expect(entry, findsOneWidget);
    expect(
      find.descendant(of: entry, matching: find.text('09:00 – 10:00')),
      findsOneWidget,
    );
  });

  calendarTest('month navigation, today and arrow keys', (tester) async {
    await openCalendar(tester);
    await tapKey(tester, CalendarPage.nextKey);
    expect(monthTitle(tester), 'Ocak 2027');
    expect(find.text('1 Ocak Cuma'), findsOneWidget);

    await tapKey(tester, CalendarPage.previousKey);
    await tapKey(tester, CalendarPage.previousKey);
    expect(monthTitle(tester), 'Kasım 2026');

    await tapKey(tester, CalendarPage.todayKey);
    expect(monthTitle(tester), 'Aralık 2026');
    expect(find.text('2 Aralık Çarşamba'), findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(find.text('3 Aralık Perşembe'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(find.text('10 Aralık Perşembe'), findsOneWidget);

    // Leaving the month by keyboard follows with the grid.
    for (var i = 0; i < 4; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
    }
    expect(monthTitle(tester), 'Ocak 2027');
    expect(find.text('7 Ocak Perşembe'), findsOneWidget);
  });

  calendarTest('swiping changes the month', (tester) async {
    await openCalendar(tester);
    await tester.fling(
      find.byKey(CalendarPage.dayKey(DateTime.utc(2026, 12, 16))),
      const Offset(-300, 0),
      1000,
    );
    await tester.pumpAndSettle();
    expect(monthTitle(tester), 'Ocak 2027');
  });

  calendarTest('new event: title, default reminder, saved on back', (
    tester,
  ) async {
    final (_, repo) = await openCalendar(tester);
    await tapKey(tester, CalendarPage.newEventKey);
    expect(find.text(l10n.newEvent), findsOneWidget);
    expect(find.byKey(EventFormPage.reminderKey(10)), findsOneWidget);
    // Today: starts at the next full hour.
    expect(find.text('11:00'), findsOneWidget);
    expect(find.text('12:00'), findsOneWidget);

    await tester.enterText(find.byKey(EventFormPage.titleKey), 'Diş hekimi');
    await back(tester);

    final saved = (await events(tester, repo)).single;
    expect(saved.title, 'Diş hekimi');
    expect(saved.start, DateTime.utc(2026, 12, 2, 11));
    expect(saved.end, DateTime.utc(2026, 12, 2, 12));
    expect(saved.reminderMinutes, [10]);
    expect(find.text('Diş hekimi'), findsOneWidget, reason: 'in the agenda');
  });

  calendarTest('explicit save without a title shows an error', (tester) async {
    final (_, repo) = await openCalendar(tester);
    await tapKey(tester, CalendarPage.newEventKey);
    await tapKey(tester, EventFormPage.saveKey);
    expect(find.text(l10n.eventTitleRequired), findsOneWidget);
    await back(tester);
    expect(await events(tester, repo), isEmpty);
  });

  calendarTest('all-day weekly event with count, color and reminders', (
    tester,
  ) async {
    final (_, repo) = await openCalendar(tester);
    await tapKey(tester, CalendarPage.agendaAddKey);
    await tester.enterText(find.byKey(EventFormPage.titleKey), 'Yüzme');

    await tapKey(tester, EventFormPage.allDayKey);
    expect(find.byKey(EventFormPage.startTimeKey), findsNothing);
    expect(
      find.byKey(EventFormPage.reminderKey(0)),
      findsOneWidget,
      reason: 'timed default replaced by "O gün, 09:00"',
    );
    expect(find.text('O gün, 09:00'), findsOneWidget);

    await tapKey(tester, EventFormPage.addReminderKey);
    await tapKey(tester, EventFormPage.reminderOptionKey(1440));
    expect(find.text('1 gün önce, 09:00'), findsOneWidget);

    await tapKey(tester, EventFormPage.repeatKey);
    await tapKey(
      tester,
      RecurrenceSheetKeys.frequency(RecurrenceFrequency.weekly),
    );
    await tapKey(tester, RecurrenceSheetKeys.weekday(DateTime.friday));
    await tapKey(tester, RecurrenceSheetKeys.end(RecurrenceEnd.count));
    await tapKey(tester, RecurrenceSheetKeys.countMinus);
    expect(find.text('Her hafta: Çar, Cum, 9 kez'), findsWidgets);
    await tapKey(tester, RecurrenceSheetKeys.done);
    expect(find.text('Her hafta: Çar, Cum, 9 kez'), findsOneWidget);

    await tapKey(tester, EventFormPage.colorKey(EventColor.green));
    await tapKey(tester, EventFormPage.saveKey);

    final saved = (await events(tester, repo)).single;
    expect(saved.allDay, isTrue);
    expect(saved.start, today);
    expect(saved.end, today);
    expect(saved.rrule, 'RRULE:FREQ=WEEKLY;BYDAY=WE,FR;COUNT=9');
    expect(saved.color, EventColor.green);
    expect(saved.reminderMinutes, [0, 1440]);
  });

  calendarTest('editing an event saves on back', (tester) async {
    late Event e;
    final (_, repo) = await openCalendar(
      tester,
      seed: (repo) async => e = await meeting(repo, start: now),
    );
    await tester.tap(find.text('Toplantı'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.editEvent), findsOneWidget);

    await tester.enterText(find.byKey(EventFormPage.titleKey), 'Proje');
    await back(tester);
    expect((await events(tester, repo)).single.title, 'Proje');
    expect((await events(tester, repo)).single.id, e.id);
  });

  calendarTest('form: delete only this occurrence, then undo', (tester) async {
    late Event e;
    final (_, repo) = await openCalendar(
      tester,
      seed: (repo) async =>
          e = await meeting(repo, start: now, rrule: 'RRULE:FREQ=DAILY'),
    );
    await tester.tap(find.text('Toplantı'));
    await tester.pumpAndSettle();
    expect(find.textContaining(l10n.eventSeriesNote), findsOneWidget);

    await tapKey(tester, EventFormPage.menuKey);
    await tapKey(tester, EventFormPage.deleteKey);
    await tapKey(tester, EventDeleteKeys.onlyThis);

    expect(find.text(l10n.eventOccurrenceDeleted), findsOneWidget);
    expect(find.text('Toplantı'), findsNothing, reason: 'back on the day');
    expect((await events(tester, repo)).single.exDates, [e.start]);

    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect((await events(tester, repo)).single.exDates, isEmpty);
    expect(find.text('Toplantı'), findsOneWidget);
  });

  calendarTest('agenda right-click: delete the whole series', (tester) async {
    final (_, repo) = await openCalendar(
      tester,
      size: desktop,
      seed: (repo) => meeting(repo, start: now, rrule: 'RRULE:FREQ=WEEKLY'),
    );
    await tester.tap(find.text('Toplantı'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.eventDelete));
    await tester.pumpAndSettle();
    await tapKey(tester, EventDeleteKeys.series);

    expect(find.text(l10n.eventDeleted), findsOneWidget);
    expect(await events(tester, repo), isEmpty);
    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(await events(tester, repo), hasLength(1));
  });

  calendarTest('wide window: grid and agenda side by side', (tester) async {
    await openCalendar(tester, size: desktop, mode: CalendarMode.month);
    expect(find.byType(VerticalDivider), findsWidgets);
    final cell = tester.getRect(
      find.byKey(CalendarPage.dayKey(DateTime.utc(2026, 12, 16))),
    );
    final header = tester.getRect(find.text('2 Aralık Çarşamba'));
    expect(header.left, greaterThan(cell.right));
    // The grid fills the height.
    expect(cell.height, greaterThan(100));
  });

  calendarTest('Ctrl+N opens a new event on the selected day', (tester) async {
    await openCalendar(tester);
    await tapKey(tester, CalendarPage.dayKey(DateTime.utc(2026, 12, 20)));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.text(l10n.newEvent), findsOneWidget);
    expect(find.text('20 Ara 2026 Paz'), findsNWidgets(2));
    expect(find.text('09:00'), findsOneWidget);
  });

  group('week and day views', () {
    EventOccurrence single(Event e) =>
        EventOccurrence(event: e, start: e.start, end: e.end);

    calendarTest('wide windows start in the week view; a day header opens '
        'the day view, which is remembered', (tester) async {
      late Event e;
      final (deps, _) = await openCalendar(
        tester,
        size: desktop,
        seed: (repo) async => e = await meeting(repo, start: now),
      );
      expect(find.byType(TimeGrid), findsOneWidget);
      for (var d = 30; d <= 36; d++) {
        expect(
          find.byKey(TimeGrid.headerKey(DateTime.utc(2026, 11, d))),
          findsOneWidget,
        );
      }
      expect(find.byKey(TimeGrid.blockKey(single(e))), findsOneWidget);
      expect(find.text('10:00 – 11:00'), findsOneWidget);

      await tapKey(tester, TimeGrid.headerKey(DateTime.utc(2026, 12, 3)));
      expect(
        find.byKey(TimeGrid.headerKey(DateTime.utc(2026, 12, 3))),
        findsOneWidget,
      );
      expect(
        find.byKey(TimeGrid.headerKey(DateTime.utc(2026, 12, 2))),
        findsNothing,
      );
      expect(deps.settings.calendarMode, 'day');

      await tapKey(tester, CalendarPage.nextKey);
      expect(
        find.byKey(TimeGrid.headerKey(DateTime.utc(2026, 12, 4))),
        findsOneWidget,
      );
      await tapKey(tester, CalendarPage.modeKey(CalendarMode.month));
      expect(find.byType(TimeGrid), findsNothing);
      expect(find.text('4 Aralık Cuma'), findsOneWidget);
      expect(deps.settings.calendarMode, 'month');
    });

    calendarTest('phones switch views from the menu', (tester) async {
      await openCalendar(tester);
      expect(find.byType(TimeGrid), findsNothing);
      await tapKey(tester, CalendarPage.moreKey);
      await tapKey(tester, CalendarPage.modeKey(CalendarMode.week));
      expect(find.byType(TimeGrid), findsOneWidget);
      expect(
        find.byKey(TimeGrid.headerKey(DateTime.utc(2026, 12, 6))),
        findsOneWidget,
      );
      // Arrow keys move the selection into the next week.
      for (var i = 0; i < 5; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      }
      await tester.pumpAndSettle();
      expect(
        find.byKey(TimeGrid.headerKey(DateTime.utc(2026, 12, 13))),
        findsOneWidget,
      );
    });

    calendarTest('tapping an empty hour starts a new event then', (
      tester,
    ) async {
      await openCalendar(tester, size: desktop);
      await tapKey(tester, TimeGrid.slotKey(DateTime.utc(2026, 12, 3), 14));
      expect(find.text(l10n.newEvent), findsOneWidget);
      expect(find.text('3 Ara 2026 Per'), findsNWidgets(2));
      expect(find.text('14:00'), findsOneWidget);
      expect(find.text('15:00'), findsOneWidget);
    });

    calendarTest('dragging an event moves it, with undo', (tester) async {
      late Event e;
      final (_, repo) = await openCalendar(
        tester,
        size: desktop,
        seed: (repo) async => e = await meeting(repo, start: now),
      );
      final block = find.byKey(TimeGrid.blockKey(single(e)));
      final dayWidth = tester
          .getRect(find.byKey(TimeGrid.headerKey(DateTime.utc(2026, 12, 3))))
          .width;
      // One day right, 1.5 hours down.
      await tester.drag(
        block,
        Offset(dayWidth, AppSizes.timeGridHour * 1.5),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.calendarEventMoved), findsOneWidget);
      var saved = (await events(tester, repo)).single;
      expect(saved.start, DateTime.utc(2026, 12, 3, 11, 30));
      expect(saved.end, DateTime.utc(2026, 12, 3, 12, 30));

      await tester.tap(find.text(l10n.undo));
      await tester.pumpAndSettle();
      saved = (await events(tester, repo)).single;
      expect(saved.start, now);
    });

    calendarTest('the bottom edge lengthens an event', (tester) async {
      late Event e;
      final (_, repo) = await openCalendar(
        tester,
        size: desktop,
        seed: (repo) async => e = await meeting(repo, start: now),
      );
      await tester.drag(
        find.byKey(TimeGrid.resizeKey(single(e))),
        const Offset(0, AppSizes.timeGridHour / 2),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.calendarEventResized), findsOneWidget);
      final saved = (await events(tester, repo)).single;
      expect(saved.start, now);
      expect(saved.end, DateTime.utc(2026, 12, 2, 11, 30));
    });

    calendarTest('touch: long-press and drag moves; repeating events stay', (
      tester,
    ) async {
      late Event single1;
      late Event weekly;
      final (_, repo) = await openCalendar(
        tester,
        mode: CalendarMode.day,
        seed: (repo) async {
          single1 = await meeting(repo, start: now);
          weekly = await meeting(
            repo,
            title: 'Haftalık',
            start: DateTime.utc(2026, 12, 2, 12),
            rrule: 'RRULE:FREQ=WEEKLY',
          );
        },
      );
      Future<void> longDrag(Finder f, Offset by) async {
        final gesture = await tester.startGesture(tester.getCenter(f));
        await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
        await gesture.moveBy(by);
        await tester.pump();
        await gesture.up();
        await tester.pumpAndSettle();
      }

      await longDrag(
        find.byKey(TimeGrid.blockKey(single(single1))),
        const Offset(0, AppSizes.timeGridHour),
      );
      final weeklyOccurrence = EventOccurrence(
        event: weekly,
        start: weekly.start,
        end: weekly.end,
      );
      await tester.ensureVisible(
        find.byKey(TimeGrid.blockKey(weeklyOccurrence)),
      );
      await tester.pumpAndSettle();
      await longDrag(
        find.byKey(TimeGrid.blockKey(weeklyOccurrence)),
        const Offset(0, AppSizes.timeGridHour),
      );
      // A repeating event opens its menu instead of moving.
      expect(find.text(l10n.eventDelete), findsOneWidget);

      final saved = {for (final e in await events(tester, repo)) e.title: e};
      expect(saved['Toplantı']!.start, DateTime.utc(2026, 12, 2, 11));
      expect(saved['Haftalık']!.start, weekly.start);
    });
  });

  group('holidays', () {
    calendarTest('a religious day shows in the agenda', (tester) async {
      await openCalendar(tester);
      await tester.tap(
        find.byKey(CalendarPage.dayKey(DateTime.utc(2026, 12, 10))),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.holidayRegaip), findsOneWidget);
      expect(find.text(l10n.holidayNight), findsOneWidget);
    });

    calendarTest('hidden religious days stay out of the agenda', (
      tester,
    ) async {
      final deps = TestDeps();
      deps.settings.flags[SettingsFlag.religiousDaysHidden] = true;
      await tester.pumpAppAt(phone, deps: deps);
      await tester.tap(find.text(l10n.navCalendar));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(CalendarPage.dayKey(DateTime.utc(2026, 12, 10))),
      );
      await tester.pumpAndSettle();
      expect(find.text(l10n.holidayRegaip), findsNothing);
    });

    calendarTest('the holidays page lists the year with long weekends', (
      tester,
    ) async {
      await openCalendar(tester);
      // Phones: in the menu with the views.
      await tapKey(tester, CalendarPage.moreKey);
      await tester.tap(find.byKey(CalendarPage.holidaysKey));
      await tester.pumpAndSettle();
      expect(find.byType(HolidaysPage), findsOneWidget);
      expect(find.text(l10n.holidayRegaip), findsOneWidget);
      // 1 January 2027 is a Friday: three days off.
      await tester.scrollUntilVisible(
        find.text(l10n.holidayNewYear),
        200,
        scrollable: find.byType(Scrollable).last,
      );
      expect(find.text(l10n.holidaysLongBreak(3)), findsOneWidget);
    });
  });
}
