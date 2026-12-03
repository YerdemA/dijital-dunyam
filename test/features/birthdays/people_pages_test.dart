import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/features/birthdays/data/drift_person_repository.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:dijital_dunyam/features/birthdays/presentation/people_page.dart';
import 'package:dijital_dunyam/features/birthdays/presentation/person_form_page.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_page.dart';
import 'package:dijital_dunyam/features/library/presentation/library_page.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const phone = Size(400, 860);

  // Wednesday 2 December 2026.
  final now = DateTime.utc(2026, 12, 2, 10);

  void peopleTest(
    String description,
    Future<void> Function(WidgetTester tester) body,
  ) {
    testWidgets(
      description,
      (tester) => withClock(Clock.fixed(now), () => body(tester)),
    );
  }

  Future<DriftPersonRepository> pump(
    WidgetTester tester, {
    Future<void> Function(DriftPersonRepository repo)? seed,
  }) async {
    final deps = TestDeps();
    final repo = DriftPersonRepository(deps.db);
    if (seed != null) await tester.runAsync(() => seed(repo));
    await tester.pumpAppAt(phone, deps: deps);
    return repo;
  }

  Future<DriftPersonRepository> openPeople(
    WidgetTester tester, {
    Future<void> Function(DriftPersonRepository repo)? seed,
  }) async {
    final repo = await pump(tester, seed: seed);
    await tester.tap(find.text(l10n.navLibrary));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LibraryPage.cardKey('people')));
    await tester.pumpAndSettle();
    return repo;
  }

  Future<List<Person>> people(
    WidgetTester tester,
    DriftPersonRepository repo,
  ) async => (await tester.runAsync(repo.getPeople))!;

  Future<void> tapKey(WidgetTester tester, Key key) async {
    await tester.ensureVisible(find.byKey(key));
    await tester.tap(find.byKey(key));
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }

  /// Opens the dropdown [field] and picks [item]; [up] = the item is above
  /// the current value (menus only build the items near it).
  Future<void> pick(
    WidgetTester tester,
    Key field,
    String item, {
    bool up = false,
  }) async {
    await tester.tap(find.byKey(field));
    await tester.pumpAndSettle();
    // While the menu is open only its items can be hit.
    final target = find.text(item).hitTestable();
    for (var i = 0; i < 40 && target.evaluate().isEmpty; i++) {
      await tester.drag(
        find.byType(Scrollable).last,
        Offset(0, up ? 120 : -120),
      );
      await tester.pumpAndSettle();
    }
    await tester.tap(target.last);
    await tester.pumpAndSettle();
  }

  peopleTest('hub card, empty state, first person via the form', (
    tester,
  ) async {
    final repo = await pump(tester);
    await tester.tap(find.text(l10n.navLibrary));
    await tester.pumpAndSettle();
    expect(find.text(l10n.libraryPeopleCount(0)), findsOneWidget);

    await tester.tap(find.byKey(LibraryPage.cardKey('people')));
    await tester.pumpAndSettle();
    expect(find.text(l10n.peopleEmptyMessage), findsOneWidget);

    await tester.tap(find.text(l10n.emptyAddFirst));
    await tester.pumpAndSettle();
    expect(find.text(l10n.newPerson), findsOneWidget);
    // Defaults to today and an on-the-day reminder.
    expect(find.text('Aralık'), findsOneWidget);
    final onTheDay = tester.widget<FilterChip>(
      find.byKey(PersonFormPage.reminderKey(Birthdays.onTheDay)),
    );
    expect(onTheDay.selected, isTrue);

    await tester.enterText(find.byKey(PersonFormPage.nameKey), 'Ayşe');
    await pick(tester, PersonFormPage.dayKey, '10');
    await tester.enterText(find.byKey(PersonFormPage.yearKey), '1990');
    await tapKey(tester, PersonFormPage.reminderKey(Birthdays.weekBefore));
    await back(tester);

    final saved = (await people(tester, repo)).single;
    expect(saved.name, 'Ayşe');
    expect((saved.month, saved.day, saved.year), (12, 10, 1990));
    expect(saved.reminderMinutes, [Birthdays.onTheDay, Birthdays.weekBefore]);

    expect(find.text('Ayşe'), findsOneWidget);
    expect(find.text('10 Aralık · 36 yaşına girecek'), findsOneWidget);
    expect(find.text('8 gün sonra'), findsOneWidget);
  });

  peopleTest('ordered by the next birthday; today first', (tester) async {
    await openPeople(
      tester,
      seed: (repo) async {
        await repo.createPerson(name: 'Ali', month: 12, day: 10, year: 1990);
        await repo.createPerson(name: 'Cem', month: 11, day: 30);
        await repo.createPerson(name: 'Burak', month: 12, day: 2, year: 2000);
      },
    );
    final names = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((t) => (t.title! as Text).data)
        .toList();
    expect(names, ['Burak', 'Ali', 'Cem']);
    expect(
      find.descendant(
        of: find.byType(ListTile),
        matching: find.text(l10n.birthdayToday),
      ),
      findsOneWidget,
    );
    expect(find.text('2 Aralık · 26 yaşına giriyor'), findsOneWidget);
    expect(find.text('30 Kasım'), findsOneWidget, reason: 'no year, no age');
    expect(find.text('363 gün sonra'), findsOneWidget);
  });

  peopleTest('invalid years keep the form open with an error', (tester) async {
    final repo = await openPeople(tester);
    await tapKey(tester, PeoplePage.newPersonKey);
    await tester.enterText(find.byKey(PersonFormPage.nameKey), 'Şubat');
    await pick(tester, PersonFormPage.monthKey, 'Şubat', up: true);
    await pick(tester, PersonFormPage.dayKey, '29');

    await tester.enterText(find.byKey(PersonFormPage.yearKey), '2023');
    await tester.pump();
    expect(find.text(l10n.personLeapDayInvalid), findsOneWidget);
    await tester.enterText(find.byKey(PersonFormPage.yearKey), '1850');
    await tester.pump();
    expect(find.text(l10n.personYearInvalid(1900, 2026)), findsOneWidget);

    await back(tester);
    expect(find.text(l10n.newPerson), findsOneWidget, reason: 'still open');
    expect(await people(tester, repo), isEmpty);

    await tester.enterText(find.byKey(PersonFormPage.yearKey), '2024');
    await tapKey(tester, PersonFormPage.saveKey);
    final saved = (await people(tester, repo)).single;
    expect((saved.month, saved.day, saved.year), (2, 29, 2024));
  });

  peopleTest('changing the month clamps the day', (tester) async {
    await openPeople(tester);
    await tapKey(tester, PeoplePage.newPersonKey);
    await pick(tester, PersonFormPage.monthKey, 'Ocak', up: true);
    await pick(tester, PersonFormPage.dayKey, '31');
    await pick(tester, PersonFormPage.monthKey, 'Nisan');
    expect(
      find.descendant(
        of: find.byKey(PersonFormPage.dayKey),
        matching: find.text('30'),
      ),
      findsOneWidget,
    );
  });

  peopleTest('edit and delete from the form, with undo', (tester) async {
    final repo = await openPeople(
      tester,
      seed: (repo) =>
          repo.createPerson(name: 'Ali', month: 6, day: 2, note: 'x'),
    );
    await tester.tap(find.text('Ali'));
    await tester.pumpAndSettle();
    expect(find.text(l10n.editPerson), findsOneWidget);

    await tester.enterText(find.byKey(PersonFormPage.nameKey), 'Ali Can');
    await tapKey(tester, PersonFormPage.reminderKey(Birthdays.onTheDay));
    await back(tester);
    final edited = (await people(tester, repo)).single;
    expect(edited.name, 'Ali Can');
    expect(edited.reminderMinutes, isEmpty);

    await tester.tap(find.text('Ali Can'));
    await tester.pumpAndSettle();
    await tapKey(tester, PersonFormPage.menuKey);
    await tapKey(tester, PersonFormPage.deleteKey);
    expect(find.text(l10n.personDeleted), findsOneWidget);
    expect(await people(tester, repo), isEmpty);
    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(find.text('Ali Can'), findsOneWidget);
  });

  peopleTest('right-click delete in the list', (tester) async {
    final repo = await openPeople(
      tester,
      seed: (repo) => repo.createPerson(name: 'Ali', month: 6, day: 2),
    );
    await tester.tap(find.text('Ali'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.personDelete));
    await tester.pumpAndSettle();
    expect(await people(tester, repo), isEmpty);
    expect(find.text(l10n.peopleEmptyMessage), findsOneWidget);
    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(find.text('Ali'), findsOneWidget);
  });

  peopleTest('birthdays show in the calendar and open the person', (
    tester,
  ) async {
    late Person ayse;
    await pump(
      tester,
      seed: (repo) async => ayse = await repo.createPerson(
        name: 'Ayşe',
        month: 12,
        day: 10,
        year: 1990,
      ),
    );
    await tester.tap(find.text(l10n.navCalendar));
    await tester.pumpAndSettle();
    await tapKey(tester, CalendarPage.dayKey(DateTime.utc(2026, 12, 10)));

    final tile = find.byKey(CalendarPage.birthdayKey(ayse.id));
    expect(tile, findsOneWidget);
    expect(
      find.descendant(of: tile, matching: find.text('Doğum günü · 36 yaş')),
      findsOneWidget,
    );
    await tester.tap(tile);
    await tester.pumpAndSettle();
    expect(find.text(l10n.editPerson), findsOneWidget);
    expect(find.text('Ayşe'), findsOneWidget);
  });
}
