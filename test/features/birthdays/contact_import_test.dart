import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/features/birthdays/data/drift_person_repository.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:dijital_dunyam/features/birthdays/domain/phone_contacts.dart';
import 'package:dijital_dunyam/features/birthdays/presentation/contact_import_page.dart';
import 'package:dijital_dunyam/features/birthdays/presentation/people_page.dart';
import 'package:dijital_dunyam/features/library/presentation/library_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const phone = Size(400, 860);
  final now = DateTime.utc(2026, 12, 2, 10);
  final t0 = DateTime.utc(2026);

  ContactBirthday contact(
    String id,
    String name,
    int month,
    int day, [
    int? year,
  ]) => ContactBirthday(
    contactId: id,
    name: name,
    month: month,
    day: day,
    year: year,
  );

  Person person(String name, int month, int day) => Person(
    id: name,
    name: name,
    month: month,
    day: day,
    createdAt: t0,
    updatedAt: t0,
  );

  group('ContactImport.candidates', () {
    test('drops impossible dates, years and duplicates; marks added', () {
      final list = ContactImport.candidates(
        [
          contact('1', 'zeynep', 3, 12, 1990),
          contact('2', 'Ali', 2, 30),
          contact('3', 'Ayşe', 2, 29, 2001), // 2001 is not a leap year
          contact('4', 'Mehmet', 7, 1, 2031), // in the future
          contact('5', '  ', 1, 1),
          contact('6', 'Zeynep', 3, 12), // same person, other account
          contact('7', 'Can', 5, 5, 1985),
        ],
        [person('can', 5, 5)],
        currentYear: 2026,
      );
      expect(
        [for (final c in list) c.birthday.contactId],
        ['3', '7', '4', '1'],
      );
      final [ayse, can, mehmet, zeynep] = list;
      expect(ayse.year, isNull);
      expect(mehmet.year, isNull);
      expect(zeynep.year, 1990);
      expect(can.added, isTrue);
      expect(zeynep.added, isFalse);
    });
  });

  group('page', () {
    void pageTest(
      String description,
      Future<void> Function(WidgetTester tester) body,
    ) {
      testWidgets(
        description,
        (tester) => withClock(Clock.fixed(now), () => body(tester)),
      );
    }

    Future<(TestDeps, DriftPersonRepository)> openPeople(
      WidgetTester tester, {
      FakePhoneContactsSource? contacts,
      Future<void> Function(DriftPersonRepository repo)? seed,
    }) async {
      final deps = TestDeps(phoneContacts: contacts);
      final repo = DriftPersonRepository(deps.db);
      if (seed != null) await tester.runAsync(() => seed(repo));
      await tester.pumpAppAt(phone, deps: deps);
      await tester.tap(find.text(l10n.navLibrary));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(LibraryPage.cardKey('people')));
      await tester.pumpAndSettle();
      return (deps, repo);
    }

    /// Lets real database work (in-memory SQLite) finish.
    Future<void> settle(WidgetTester tester, bool Function() done) async {
      for (var i = 0; i < 50 && !done(); i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      await tester.pumpAndSettle();
    }

    pageTest('hidden without an address book (Windows)', (tester) async {
      await openPeople(tester);
      expect(find.byKey(PeoplePage.importKey), findsNothing);
      expect(find.byKey(PeoplePage.emptyImportKey), findsNothing);
    });

    pageTest('imports the chosen birthdays, skipping added ones', (
      tester,
    ) async {
      final source = FakePhoneContactsSource()
        ..contacts.addAll([
          contact('1', 'Zeynep', 3, 12, 1990),
          contact('2', 'Can', 5, 5),
          contact('3', 'Deniz', 8, 20),
        ]);
      final (_, repo) = await openPeople(
        tester,
        contacts: source,
        seed: (repo) => repo.createPerson(name: 'Can', month: 5, day: 5),
      );

      await tester.tap(find.byKey(PeoplePage.importKey));
      await settle(
        tester,
        () => find.byKey(ContactImportPage.addKey).evaluate().isNotEmpty,
      );
      expect(source.requests, 1);
      expect(find.text('5 Mayıs · ${l10n.contactsAlreadyAdded}'), findsOne);
      expect(find.text('12 Mart 1990'), findsOneWidget);
      expect(find.text(l10n.contactsAddSelected(2)), findsOneWidget);

      // Leave Deniz out.
      await tester.tap(find.byKey(ContactImportPage.rowKey('3|8|20')));
      await tester.pumpAndSettle();
      expect(find.text(l10n.contactsAddSelected(1)), findsOneWidget);

      await tester.tap(find.byKey(ContactImportPage.addKey));
      await settle(
        tester,
        () => find.text(l10n.contactsAdded(1)).evaluate().isNotEmpty,
      );
      expect(find.text(l10n.contactsAdded(1)), findsOneWidget);
      expect(find.byType(ContactImportPage), findsNothing);

      final people = (await tester.runAsync(repo.getPeople))!;
      expect(people.map((p) => p.name), unorderedEquals(['Can', 'Zeynep']));
      final zeynep = people.firstWhere((p) => p.name == 'Zeynep');
      expect((zeynep.month, zeynep.day, zeynep.year), (3, 12, 1990));
      expect(zeynep.reminderMinutes, [Birthdays.onTheDay]);
    });

    pageTest('select all toggles every new contact', (tester) async {
      final source = FakePhoneContactsSource()
        ..contacts.addAll([
          contact('1', 'Zeynep', 3, 12),
          contact('2', 'Deniz', 8, 20),
        ]);
      await openPeople(tester, contacts: source);
      // From the empty state.
      await tester.tap(find.byKey(PeoplePage.emptyImportKey));
      await settle(
        tester,
        () => find.byKey(ContactImportPage.addKey).evaluate().isNotEmpty,
      );
      expect(find.text(l10n.contactsSelectNone), findsOneWidget);
      await tester.tap(find.byKey(ContactImportPage.selectAllKey));
      await tester.pumpAndSettle();
      expect(find.text(l10n.contactsAddSelected(0)), findsOneWidget);
      await tester.tap(find.byKey(ContactImportPage.selectAllKey));
      await tester.pumpAndSettle();
      expect(find.text(l10n.contactsAddSelected(2)), findsOneWidget);
    });

    pageTest('denied: explains, then asks again', (tester) async {
      final source = FakePhoneContactsSource()
        ..nextAccess = ContactsAccess.notAsked
        ..contacts.add(contact('1', 'Zeynep', 3, 12));
      await openPeople(tester, contacts: source);
      await tester.tap(find.byKey(PeoplePage.importKey));
      await settle(
        tester,
        () => find.byKey(ContactImportPage.allowKey).evaluate().isNotEmpty,
      );
      expect(find.text(l10n.contactsPermissionTitle), findsOneWidget);

      source.nextAccess = ContactsAccess.granted;
      await tester.tap(find.byKey(ContactImportPage.allowKey));
      await settle(
        tester,
        () => find.byKey(ContactImportPage.addKey).evaluate().isNotEmpty,
      );
      expect(source.requests, 2);
      expect(find.text('Zeynep'), findsOneWidget);
    });

    pageTest('blocked: opens the app settings', (tester) async {
      final source = FakePhoneContactsSource(current: ContactsAccess.denied);
      await openPeople(tester, contacts: source);
      await tester.tap(find.byKey(PeoplePage.importKey));
      await settle(
        tester,
        () => find.byKey(ContactImportPage.settingsKey).evaluate().isNotEmpty,
      );
      await tester.tap(find.byKey(ContactImportPage.settingsKey));
      await tester.pumpAndSettle();
      expect(source.settingsOpened, 1);
    });

    pageTest('no birthdays in the address book', (tester) async {
      await openPeople(tester, contacts: FakePhoneContactsSource());
      await tester.tap(find.byKey(PeoplePage.importKey));
      await settle(
        tester,
        () => find.text(l10n.contactsNone).evaluate().isNotEmpty,
      );
      expect(find.text(l10n.contactsNone), findsOneWidget);
      expect(find.byKey(ContactImportPage.addKey), findsNothing);
    });
  });
}
