import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/layout/adaptive_scaffold.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/widgets/quick_add_sheet.dart';
import 'package:dijital_dunyam/features/library/presentation/library_page.dart';
import 'package:dijital_dunyam/features/lists/data/drift_collection_repository.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:dijital_dunyam/features/lists/presentation/collection_page.dart';
import 'package:dijital_dunyam/features/lists/presentation/item_form_page.dart';
import 'package:dijital_dunyam/features/lists/presentation/lists_page.dart';
import 'package:dijital_dunyam/features/lists/presentation/new_list_item_flow.dart';
import 'package:dijital_dunyam/features/lists/presentation/widgets/item_card.dart';
import 'package:dijital_dunyam/features/notes/data/drift_note_repository.dart';
import 'package:dijital_dunyam/features/notes/presentation/note_editor_page.dart';
import 'package:dijital_dunyam/features/notes/presentation/notes_page.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/pump_app.dart';

/// Step 5 of Faz 2: quick add → list item, two-pane lists, keyboard
/// shortcuts and search bar width.
void main() {
  final l10n = AppLocalizationsTr();
  const phone = Size(400, 800);
  const desktop = Size(1400, 900);

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    bool control = false,
  }) async {
    if (control) await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(key);
    if (control) await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  Future<void> openLibraryCard(WidgetTester tester, String id) async {
    await tester.tap(find.text(l10n.navLibrary));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LibraryPage.cardKey(id)));
    await tester.pumpAndSettle();
  }

  Future<(TestDeps, DriftCollectionRepository)> pumpWithLists(
    WidgetTester tester,
    List<String> names, {
    Size size = phone,
  }) async {
    final deps = TestDeps();
    final repo = DriftCollectionRepository(deps.db);
    await tester.runAsync(() async {
      for (final name in names) {
        await repo.createCollection(
          name: name,
          template: CollectionTemplate.book,
        );
      }
    });
    await tester.pumpAppAt(size, deps: deps);
    return (deps, repo);
  }

  Future<void> quickAddListItem(WidgetTester tester) async {
    await tester.tap(find.byKey(AdaptiveScaffold.fabKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.quickAddListItem));
    await tester.pumpAndSettle();
  }

  group('quick add → list item', () {
    testWidgets('no list yet: create one, then its item form', (tester) async {
      final (_, repo) = await pumpWithLists(tester, []);
      await quickAddListItem(tester);
      expect(find.byType(QuickAddSheet), findsNothing);
      expect(find.text(l10n.newList), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'Filmler');
      await tester.tap(find.text(l10n.templateMovie));
      await tester.tap(find.text(l10n.create));
      await tester.pumpAndSettle();

      expect(find.byType(ItemFormPage), findsOneWidget);
      expect(find.text(l10n.subtitleMovie), findsOneWidget);
      final lists = (await tester.runAsync(repo.getCollections))!;
      expect(lists.single.name, 'Filmler');
    });

    testWidgets('cancelling the new list dialog opens nothing', (tester) async {
      await pumpWithLists(tester, []);
      await quickAddListItem(tester);
      await tester.tap(find.text(l10n.cancel));
      await tester.pumpAndSettle();
      expect(find.byType(ItemFormPage), findsNothing);
    });

    testWidgets('one list: straight to its form; saved item lands there', (
      tester,
    ) async {
      final (_, repo) = await pumpWithLists(tester, ['Kitaplarım']);
      await quickAddListItem(tester);
      expect(find.byType(ItemFormPage), findsOneWidget);

      await tester.enterText(find.byKey(ItemFormPage.titleKey), 'Sefiller');
      await tester.tap(find.byKey(ItemFormPage.saveKey));
      await tester.pumpAndSettle();
      expect(find.byType(ItemFormPage), findsNothing);

      final list = (await tester.runAsync(repo.getCollections))!.single;
      final items = (await tester.runAsync(
        () => repo.watchItems(list.id).first,
      ))!;
      expect(items.single.title, 'Sefiller');
    });

    testWidgets('several lists: pick one', (tester) async {
      final (_, repo) = await pumpWithLists(tester, ['Kitaplar', 'Oyunlar']);
      final lists = (await tester.runAsync(repo.getCollections))!;
      await quickAddListItem(tester);
      expect(find.text(l10n.quickAddPickList), findsOneWidget);

      await tester.tap(find.byKey(pickListTileKey(lists[1].id)));
      await tester.pumpAndSettle();
      expect(find.byType(ItemFormPage), findsOneWidget);
      final form = tester.widget<ItemFormPage>(find.byType(ItemFormPage));
      expect(form.collectionId, lists[1].id);
    });
  });

  group('two-pane lists (≥ 1200 px)', () {
    testWidgets('first list is selected; tapping another switches', (
      tester,
    ) async {
      final (_, repo) = await pumpWithLists(tester, [
        'Kitaplar',
        'Oyunlar',
      ], size: desktop);
      final lists = (await tester.runAsync(repo.getCollections))!;
      await tester.runAsync(
        () => repo.createItem(collectionId: lists[1].id, title: 'Zelda'),
      );
      await openLibraryCard(tester, 'lists');

      expect(find.byType(ListsPage), findsOneWidget);
      final detail = find.byType(CollectionPage);
      expect(detail, findsOneWidget);
      expect(tester.widget<CollectionPage>(detail).collectionId, lists[0].id);
      expect(find.text(l10n.itemsEmptyMessage), findsOneWidget);
      // Embedded detail: no second back button.
      expect(find.byType(BackButton), findsOneWidget);

      await tester.tap(find.byKey(ListsPage.tileKey(lists[1].id)));
      await tester.pumpAndSettle();
      expect(tester.widget<CollectionPage>(detail).collectionId, lists[1].id);
      expect(find.byType(ItemCard), findsOneWidget);
      expect(find.byType(ListsPage), findsOneWidget, reason: 'not pushed');
    });

    testWidgets('a new list is selected; deleting falls back to the first', (
      tester,
    ) async {
      await pumpWithLists(tester, ['Kitaplar'], size: desktop);
      await openLibraryCard(tester, 'lists');

      await tester.tap(find.byKey(ListsPage.newListKey));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'Diziler',
      );
      await tester.tap(find.text(l10n.create));
      await tester.pumpAndSettle();
      final appBarTitle = find.descendant(
        of: find.byType(CollectionPage),
        matching: find.text('Diziler'),
      );
      expect(appBarTitle, findsOneWidget);

      await tester.tap(
        find.widgetWithText(Card, 'Diziler'),
        buttons: kSecondaryButton,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.listDelete));
      await tester.pumpAndSettle();
      expect(
        find.descendant(
          of: find.byType(CollectionPage),
          matching: find.text('Kitaplar'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('narrow window still opens the list full page', (tester) async {
      final (_, repo) = await pumpWithLists(tester, [
        'Kitaplar',
      ], size: const Size(1000, 800));
      final list = (await tester.runAsync(repo.getCollections))!.single;
      await openLibraryCard(tester, 'lists');
      expect(find.byType(CollectionPage), findsNothing);
      await tester.tap(find.byKey(ListsPage.tileKey(list.id)));
      await tester.pumpAndSettle();
      expect(find.byType(ListsPage), findsNothing);
      expect(find.byType(CollectionPage), findsOneWidget);
    });
  });

  group('keyboard shortcuts', () {
    testWidgets('Ctrl+N on a tab opens quick add', (tester) async {
      await tester.pumpAppAt(desktop);
      await press(tester, LogicalKeyboardKey.keyN, control: true);
      expect(find.byType(QuickAddSheet), findsOneWidget);
      await press(tester, LogicalKeyboardKey.escape);
      expect(find.byType(QuickAddSheet), findsNothing);
    });

    testWidgets('notes: Ctrl+F focuses search, Esc clears, Esc goes back', (
      tester,
    ) async {
      await tester.pumpAppAt(desktop);
      await openLibraryCard(tester, 'notes');

      await press(tester, LogicalKeyboardKey.keyF, control: true);
      final field = find.descendant(
        of: find.byKey(NotesPage.searchKey),
        matching: find.byType(EditableText),
      );
      expect(tester.widget<EditableText>(field).focusNode.hasFocus, isTrue);

      await tester.enterText(find.byKey(NotesPage.searchKey), 'abc');
      await tester.pumpAndSettle();
      await press(tester, LogicalKeyboardKey.escape);
      expect(tester.widget<EditableText>(field).controller.text, isEmpty);
      expect(find.byType(NotesPage), findsOneWidget);

      await press(tester, LogicalKeyboardKey.escape);
      expect(find.byType(NotesPage), findsNothing);
      expect(find.byType(LibraryPage), findsOneWidget);
    });

    testWidgets('notes: Ctrl+N opens a new note; Esc closes and saves', (
      tester,
    ) async {
      final deps = await tester.pumpAppAt(desktop);
      await openLibraryCard(tester, 'notes');
      await press(tester, LogicalKeyboardKey.keyN, control: true);
      expect(find.byType(NoteEditorPage), findsOneWidget);
      expect(find.byType(QuickAddSheet), findsNothing);

      await tester.enterText(find.byType(TextField).last, 'Esc ile kayıt');
      await tester.pump(const Duration(seconds: 1));
      await press(tester, LogicalKeyboardKey.escape);
      expect(find.byType(NoteEditorPage), findsNothing);

      final notes = (await tester.runAsync(
        () => DriftNoteRepository(deps.db).watchNotes().first,
      ))!;
      expect(notes, hasLength(1));
    });

    testWidgets('list: Ctrl+N opens the item form; Esc saves and closes', (
      tester,
    ) async {
      final (_, repo) = await pumpWithLists(tester, ['Kitaplar']);
      final list = (await tester.runAsync(repo.getCollections))!.single;
      await openLibraryCard(tester, 'lists');
      await tester.tap(find.byKey(ListsPage.tileKey(list.id)));
      await tester.pumpAndSettle();

      await press(tester, LogicalKeyboardKey.keyN, control: true);
      expect(find.byType(ItemFormPage), findsOneWidget);
      await tester.enterText(find.byKey(ItemFormPage.titleKey), 'Sefiller');
      await press(tester, LogicalKeyboardKey.escape);

      expect(find.byType(ItemFormPage), findsNothing);
      expect(find.byType(ItemCard), findsOneWidget);
    });

    testWidgets('lists overview: Ctrl+N asks for a new list', (tester) async {
      await tester.pumpAppAt(phone);
      await openLibraryCard(tester, 'lists');
      await press(tester, LogicalKeyboardKey.keyN, control: true);
      expect(find.text(l10n.newList), findsOneWidget);
    });
  });

  testWidgets('search bars stop growing on wide windows', (tester) async {
    await tester.pumpAppAt(desktop);
    await openLibraryCard(tester, 'notes');
    expect(
      tester.getSize(find.byKey(NotesPage.searchKey)).width,
      AppSizes.searchBarMaxWidth,
    );
  });
}
