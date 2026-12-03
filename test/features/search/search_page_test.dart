import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/widgets/search_button.dart';
import 'package:dijital_dunyam/features/birthdays/data/drift_person_repository.dart';
import 'package:dijital_dunyam/features/birthdays/presentation/person_form_page.dart';
import 'package:dijital_dunyam/features/calendar/data/drift_event_repository.dart';
import 'package:dijital_dunyam/features/lists/data/drift_collection_repository.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:dijital_dunyam/features/lists/presentation/item_form_page.dart';
import 'package:dijital_dunyam/features/notes/data/drift_note_repository.dart';
import 'package:dijital_dunyam/features/routines/data/drift_routine_repository.dart';
import 'package:dijital_dunyam/features/search/presentation/search_page.dart';
import 'package:dijital_dunyam/features/tables/data/drift_grid_repository.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/today/presentation/today_page.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const phone = Size(400, 860);
  const desktop = Size(1400, 900);
  final now = DateTime.utc(2026, 12, 2, 10);

  void searchTest(
    String description,
    Future<void> Function(WidgetTester tester) body,
  ) {
    testWidgets(
      description,
      (tester) => withClock(Clock.fixed(now), () => body(tester)),
    );
  }

  /// One "Deniz" record in every module (+ one that does not match).
  Future<({String personId, String itemId})> seed(
    WidgetTester tester,
    TestDeps deps,
  ) async => (await tester.runAsync(() async {
    final db = deps.db;
    await DriftNoteRepository(db).createNote(title: 'Deniz kenarı');
    await DriftNoteRepository(db).createNote(title: 'Market');
    await DriftEventRepository(db).createEvent(
      title: 'Deniz ile kahve',
      allDay: false,
      start: DateTime.utc(2026, 12, 9, 14),
      end: DateTime.utc(2026, 12, 9, 15),
    );
    await DriftRoutineRepository(
      db,
    ).createRoutine(name: 'Deniz yürüyüşü', startDate: DateTime.utc(2026, 12));
    final person = await DriftPersonRepository(db)
        .createPerson(name: 'Deniz', month: 12, day: 5);
    final lists = DriftCollectionRepository(db);
    final books = await lists.createCollection(
      name: 'Kitaplar',
      template: CollectionTemplate.book,
    );
    final item = await lists.createItem(
      collectionId: books.id,
      title: 'Denizler Altında',
      subtitle: 'Jules Verne',
    );
    final grids = DriftGridRepository(db);
    final grid = await grids.createGrid(
      name: 'Hafta',
      kind: GridKind.blank,
      rows: ['A'],
      columns: ['B'],
    );
    await grids.setCell(
      grid.id,
      grid.rows.single.id,
      grid.columns.single.id,
      text: 'Deniz dersi',
    );
    return (personId: person.id, itemId: item.id);
  }))!;

  Future<void> type(WidgetTester tester, String text) async {
    await tester.enterText(find.byKey(SearchPage.fieldKey), text);
    await tester.pump(SearchPage.debounce);
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }

  Finder group(String name) => find.byKey(SearchPage.groupKey(name));

  Future<void> reveal(WidgetTester tester, Finder finder) =>
      tester.scrollUntilVisible(
        finder,
        200,
        scrollable: find.descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        ),
      );

  searchTest('finds every module, Turkish-insensitive', (tester) async {
    final deps = TestDeps();
    await seed(tester, deps);
    await tester.pumpAppAt(phone, deps: deps);

    await tester.tap(find.byKey(SearchButton.buttonKey));
    await tester.pumpAndSettle();
    expect(find.text(l10n.searchPrompt), findsOneWidget);

    await type(tester, 'DENİZ');
    for (final name in ['notes', 'events', 'routines']) {
      expect(group(name), findsOneWidget, reason: name);
    }
    expect(find.text('Deniz kenarı'), findsOneWidget);
    expect(find.text('Market'), findsNothing);
    expect(find.text('Deniz ile kahve'), findsOneWidget);
    expect(find.text('Deniz yürüyüşü'), findsOneWidget);
    await reveal(tester, group('tables'));
    for (final name in ['people', 'items', 'tables']) {
      expect(group(name), findsOneWidget, reason: name);
    }
    expect(find.text('Denizler Altında'), findsOneWidget);
    expect(find.text('Kitaplar · Jules Verne'), findsOneWidget);
    expect(find.text('Hafta'), findsOneWidget, reason: 'by its cell text');

    // Every word must match.
    await type(tester, 'deniz kahve');
    expect(find.text('Deniz ile kahve'), findsOneWidget);
    expect(find.text('Deniz kenarı'), findsNothing);
    expect(find.text(l10n.searchResultCount(1)), findsOneWidget);
  });

  searchTest('no results, clear, Esc closes', (tester) async {
    await tester.pumpAppAt(desktop);
    await tester.tap(find.byKey(SearchButton.buttonKey));
    await tester.pumpAndSettle();

    await type(tester, 'yok');
    expect(find.text(l10n.searchNoResults('yok')), findsOneWidget);

    await tester.tap(find.byKey(SearchPage.clearKey));
    await tester.pumpAndSettle();
    expect(find.text(l10n.searchPrompt), findsOneWidget);
    expect(find.byKey(SearchPage.clearKey), findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(SearchPage), findsNothing);
    expect(find.byType(TodayPage), findsOneWidget);
  });

  searchTest('Ctrl+F opens the search from a tab', (tester) async {
    await tester.pumpAppAt(desktop);
    await tester.tap(find.text(l10n.navCalendar));
    await tester.pumpAndSettle();

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
    expect(find.byType(SearchPage), findsOneWidget);
    final field = tester.widget<EditableText>(
      find.descendant(
        of: find.byKey(SearchPage.fieldKey),
        matching: find.byType(EditableText),
      ),
    );
    expect(field.focusNode.hasFocus, isTrue);
  });

  searchTest('a result opens its record; back returns to the results', (
    tester,
  ) async {
    final deps = TestDeps();
    final ids = await seed(tester, deps);
    await tester.pumpAppAt(phone, deps: deps);
    await tester.tap(find.byKey(SearchButton.buttonKey));
    await tester.pumpAndSettle();
    await type(tester, 'deniz');

    await reveal(tester, find.byKey(SearchPage.resultKey(ids.personId)));
    await tester.tap(find.byKey(SearchPage.resultKey(ids.personId)));
    await tester.pumpAndSettle();
    expect(find.byKey(PersonFormPage.nameKey), findsOneWidget);
    await back(tester);
    expect(find.byType(SearchPage), findsOneWidget);
    expect(find.text('Deniz kenarı'), findsOneWidget);

    await reveal(tester, find.byKey(SearchPage.resultKey(ids.itemId)));
    await tester.tap(find.byKey(SearchPage.resultKey(ids.itemId)));
    await tester.pumpAndSettle();
    expect(find.byKey(ItemFormPage.titleKey), findsOneWidget);
    await back(tester);
    expect(find.byType(SearchPage), findsOneWidget);

    await back(tester);
    expect(find.byType(TodayPage), findsOneWidget);
  });
}
