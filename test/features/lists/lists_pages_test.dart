import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/theme/app_theme_style.dart';
import 'package:dijital_dunyam/features/library/presentation/library_page.dart';
import 'package:dijital_dunyam/features/lists/data/drift_collection_repository.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:dijital_dunyam/features/lists/presentation/collection_page.dart';
import 'package:dijital_dunyam/features/lists/presentation/item_form_page.dart';
import 'package:dijital_dunyam/features/lists/presentation/lists_page.dart';
import 'package:dijital_dunyam/features/lists/presentation/widgets/item_card.dart';
import 'package:dijital_dunyam/features/lists/presentation/widgets/rating_stars.dart';
import 'package:dijital_dunyam/features/settings/domain/appearance_settings.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const phone = Size(400, 800);

  /// Opens Kütüphane → Listeler, optionally after seeding the database.
  Future<(TestDeps, DriftCollectionRepository)> openLists(
    WidgetTester tester, {
    Size size = phone,
    Future<void> Function(DriftCollectionRepository repo)? seed,
    AppearanceSettings? appearance,
  }) async {
    final deps = TestDeps(
      settings: InMemorySettingsRepository(appearance: appearance),
    );
    final repo = DriftCollectionRepository(deps.db);
    if (seed != null) await tester.runAsync(() => seed(repo));
    await tester.pumpAppAt(size, deps: deps);
    await tester.tap(find.text(l10n.navLibrary));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(LibraryPage.cardKey('lists')));
    await tester.pumpAndSettle();
    return (deps, repo);
  }

  /// Seeds one book list and opens it.
  Future<(TestDeps, DriftCollectionRepository, Collection)> openBooks(
    WidgetTester tester, {
    Size size = phone,
    Future<void> Function(DriftCollectionRepository repo, Collection c)? seed,
    AppearanceSettings? appearance,
  }) async {
    late Collection books;
    final (deps, repo) = await openLists(
      tester,
      size: size,
      appearance: appearance,
      seed: (repo) async {
        books = await repo.createCollection(
          name: 'Kitaplarım',
          template: CollectionTemplate.book,
        );
        await seed?.call(repo, books);
      },
    );
    // Narrow: opens the list; wide (two-pane): selects it.
    await tester.tap(find.byKey(ListsPage.tileKey(books.id)));
    await tester.pumpAndSettle();
    return (deps, repo, books);
  }

  Future<List<CollectionItem>> items(
    WidgetTester tester,
    DriftCollectionRepository repo,
    String collectionId,
  ) async =>
      (await tester.runAsync(() => repo.watchItems(collectionId).first))!;

  Future<void> back(WidgetTester tester) async {
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
  }

  testWidgets('hub shows the list count and opens the lists', (tester) async {
    await openLists(
      tester,
      seed: (repo) => repo.createCollection(
        name: 'Filmler',
        template: CollectionTemplate.movie,
      ),
    );
    expect(find.byType(ListsPage), findsOneWidget);
    expect(find.text('Filmler'), findsOneWidget);
    expect(find.text(l10n.listEmpty), findsOneWidget);
    await back(tester);
    expect(find.text(l10n.libraryListsCount(1)), findsOneWidget);
  });

  testWidgets('create a list → it opens empty', (tester) async {
    await openLists(tester);
    expect(find.text(l10n.listsEmptyMessage), findsOneWidget);

    await tester.tap(find.byKey(ListsPage.newListKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.create));
    await tester.pumpAndSettle();
    expect(find.text(l10n.listNameRequired), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Oyunlar');
    await tester.tap(find.text(l10n.templateGame));
    await tester.tap(find.text(l10n.create));
    await tester.pumpAndSettle();

    expect(find.byType(CollectionPage), findsOneWidget);
    expect(find.text('Oyunlar'), findsOneWidget);
    expect(find.text(l10n.itemsEmptyMessage), findsOneWidget);
    // Game wording in the status chips.
    expect(find.text(l10n.statusGameInProgress), findsOneWidget);
  });

  testWidgets('add an item with status, rating and cover', (tester) async {
    final (deps, repo, books) = await openBooks(tester);
    deps.covers.nextPick = 'cover1.jpg';

    await tester.tap(find.byKey(CollectionPage.newItemKey));
    await tester.pumpAndSettle();
    expect(find.byType(ItemFormPage), findsOneWidget);
    expect(find.text(l10n.subtitleBook), findsOneWidget);

    await tester.enterText(find.byKey(ItemFormPage.titleKey), 'Sefiller');
    await tester.enterText(find.byKey(ItemFormPage.subtitleKey), 'Hugo');
    await tester.tap(find.byKey(ItemFormPage.statusKey(ItemStatus.done)));
    await tester.tap(find.byKey(RatingInput.starKey(4)));
    await tester.tap(find.byKey(ItemFormPage.coverKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ItemFormPage.saveKey));
    await tester.pumpAndSettle();

    expect(find.byType(ItemCard), findsOneWidget);
    expect(find.text('Sefiller'), findsOneWidget);
    expect(find.text(l10n.statusBookDone), findsWidgets);
    final item = (await items(tester, repo, books.id)).single;
    expect(item.subtitle, 'Hugo');
    expect(item.status, ItemStatus.done);
    expect(item.rating, 4);
    expect(item.coverFile, 'cover1.jpg');
    expect(item.finishedAt, isNotNull);
    expect(deps.covers.deleted, isEmpty);
  });

  testWidgets('saving without a title shows an error', (tester) async {
    await openBooks(tester);
    await tester.tap(find.byKey(CollectionPage.newItemKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ItemFormPage.saveKey));
    await tester.pumpAndSettle();
    expect(find.text(l10n.itemTitleRequired), findsOneWidget);
    expect(find.byType(ItemFormPage), findsOneWidget);
  });

  testWidgets('back without a title discards, incl. the picked cover', (
    tester,
  ) async {
    final (deps, repo, books) = await openBooks(tester);
    deps.covers.nextPick = 'orphan.jpg';
    await tester.tap(find.byKey(CollectionPage.newItemKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ItemFormPage.coverKey));
    await tester.pumpAndSettle();
    await back(tester);

    expect(await items(tester, repo, books.id), isEmpty);
    expect(deps.covers.deleted, ['orphan.jpg']);
  });

  testWidgets('back saves edits; replaced cover file is removed', (
    tester,
  ) async {
    final (deps, repo, books) = await openBooks(
      tester,
      seed: (repo, c) => repo.createItem(
        collectionId: c.id,
        title: 'Eski',
        coverFile: 'old.jpg',
      ),
    );
    deps.covers.nextPick = 'new.jpg';
    await tester.tap(find.text('Eski'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(ItemFormPage.titleKey), 'Yeni');
    await tester.tap(find.byKey(ItemFormPage.coverKey));
    await tester.pumpAndSettle();
    await back(tester);

    final item = (await items(tester, repo, books.id)).single;
    expect(item.title, 'Yeni');
    expect(item.coverFile, 'new.jpg');
    expect(deps.covers.deleted, ['old.jpg']);
  });

  testWidgets('removing a cover falls back to initials', (tester) async {
    final (deps, repo, books) = await openBooks(
      tester,
      seed: (repo, c) => repo.createItem(
        collectionId: c.id,
        title: 'Kapaklı',
        coverFile: 'c.jpg',
      ),
    );
    await tester.tap(find.text('Kapaklı'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ItemFormPage.removeCoverKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ItemFormPage.saveKey));
    await tester.pumpAndSettle();

    expect((await items(tester, repo, books.id)).single.coverFile, isNull);
    expect(deps.covers.deleted, ['c.jpg']);
  });

  testWidgets('a failing picker shows a message', (tester) async {
    final (deps, _, _) = await openBooks(tester);
    deps.covers.failPick = true;
    await tester.tap(find.byKey(CollectionPage.newItemKey));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ItemFormPage.coverKey));
    await tester.pumpAndSettle();
    expect(find.text(l10n.itemCoverFailed), findsOneWidget);
  });

  testWidgets('status filter and Turkish-aware search', (tester) async {
    await openBooks(
      tester,
      seed: (repo, c) async {
        await repo.createItem(
          collectionId: c.id,
          title: 'İnce Memed',
          status: ItemStatus.done,
        );
        await repo.createItem(collectionId: c.id, title: 'Sefiller');
      },
    );
    final doneChip = find.byKey(CollectionPage.statusChipKey(ItemStatus.done));
    await tester.ensureVisible(doneChip);
    await tester.pumpAndSettle();
    await tester.tap(doneChip);
    await tester.pumpAndSettle();
    expect(find.text('İnce Memed'), findsOneWidget);
    expect(find.text('Sefiller'), findsNothing);

    final allChip = find.byKey(CollectionPage.statusChipKey(null));
    await tester.ensureVisible(allChip);
    await tester.pumpAndSettle();
    await tester.tap(allChip);
    await tester.enterText(find.byKey(CollectionPage.searchKey), 'INCE');
    await tester.pumpAndSettle();
    expect(find.text('İnce Memed'), findsOneWidget);
    expect(find.text('Sefiller'), findsNothing);

    await tester.enterText(find.byKey(CollectionPage.searchKey), 'yok');
    await tester.pumpAndSettle();
    expect(find.text(l10n.itemsNoResults), findsOneWidget);
  });

  testWidgets('long press changes status; delete has undo', (tester) async {
    final (_, repo, books) = await openBooks(
      tester,
      seed: (repo, c) => repo.createItem(collectionId: c.id, title: 'Kitap'),
    );
    await tester.longPress(find.text('Kitap'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ListTile, l10n.statusBookInProgress));
    await tester.pumpAndSettle();
    expect(
      (await items(tester, repo, books.id)).single.status,
      ItemStatus.inProgress,
    );

    await tester.longPress(find.text('Kitap'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.itemDelete));
    await tester.pumpAndSettle();
    expect(find.byType(ItemCard), findsNothing);
    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(find.byType(ItemCard), findsOneWidget);
  });

  testWidgets('right click on a list: rename and delete with undo', (
    tester,
  ) async {
    await openLists(
      tester,
      // Desktop menu, single pane (two-pane is tested separately).
      size: const Size(1000, 800),
      seed: (repo) => repo.createCollection(
        name: 'Diziler',
        template: CollectionTemplate.series,
      ),
    );
    await tester.tap(find.text('Diziler'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.editList));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Dizilerim');
    await tester.tap(find.text(l10n.save));
    await tester.pumpAndSettle();
    expect(find.text('Dizilerim'), findsOneWidget);

    await tester.tap(find.text('Dizilerim'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.listDelete));
    await tester.pumpAndSettle();
    expect(find.text('Dizilerim'), findsNothing);
    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(find.text('Dizilerim'), findsOneWidget);
  });

  testWidgets('item form delete has undo', (tester) async {
    await openBooks(
      tester,
      seed: (repo, c) =>
          repo.createItem(collectionId: c.id, title: 'Silinecek'),
    );
    await tester.tap(find.text('Silinecek'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(ItemFormPage.menuKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.itemDelete));
    await tester.pumpAndSettle();
    expect(find.byType(ItemFormPage), findsNothing);
    expect(find.text('Silinecek'), findsNothing);
    await tester.tap(find.text(l10n.undo));
    await tester.pumpAndSettle();
    expect(find.text('Silinecek'), findsOneWidget);
  });

  for (final size in [const Size(320, 640), const Size(1280, 800)]) {
    testWidgets('grid and form render without overflow at ${size.width}px', (
      tester,
    ) async {
      await openBooks(
        tester,
        size: size,
        seed: (repo, c) async {
          for (var i = 0; i < 7; i++) {
            await repo.createItem(
              collectionId: c.id,
              title: 'Çok uzun bir kitap başlığı numarası $i',
              subtitle: 'Uzun bir yazar adı soyadı',
              status: ItemStatus.values[i % ItemStatus.values.length],
              rating: i % 5 + 1,
            );
          }
        },
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.byType(ItemCard).first);
      await tester.pumpAndSettle();
      expect(find.byType(ItemFormPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  for (final style in AppThemeStyle.values) {
    for (final mode in [AppThemeMode.light, AppThemeMode.dark]) {
      testWidgets('lists render in ${style.name}/${mode.name}', (tester) async {
        await openBooks(
          tester,
          appearance: AppearanceSettings(style: style, mode: mode),
          seed: (repo, c) =>
              repo.createItem(collectionId: c.id, title: 'Kitap', rating: 3),
        );
        expect(tester.takeException(), isNull);
        await tester.tap(find.text('Kitap'));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}
