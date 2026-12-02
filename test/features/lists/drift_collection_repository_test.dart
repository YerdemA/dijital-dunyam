import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/features/lists/data/drift_collection_repository.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late DriftCollectionRepository repo;
  final t0 = DateTime.utc(2026, 12, 2, 9);

  setUp(() {
    db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    repo = DriftCollectionRepository(db);
  });

  tearDown(() => db.close());

  Future<T> at<T>(int minutes, Future<T> Function() body) =>
      withClock(Clock.fixed(t0.add(Duration(minutes: minutes))), body);

  Future<Collection> books() => repo.createCollection(
    name: 'Okuma listem',
    template: CollectionTemplate.book,
  );

  Future<List<String>> itemTitles(
    String collectionId, {
    ItemStatus? status,
    String query = '',
  }) async =>
      (await repo.watchItems(collectionId, status: status, query: query).first)
          .map((i) => i.title)
          .toList();

  group('collections', () {
    test('create trims the name and rejects blanks', () async {
      final c = await repo.createCollection(
        name: '  Filmler ',
        template: CollectionTemplate.movie,
      );
      expect(c.name, 'Filmler');
      expect(c.template, CollectionTemplate.movie);
      expect(
        () => repo.createCollection(
          name: ' ',
          template: CollectionTemplate.custom,
        ),
        throwsArgumentError,
      );
    });

    test('summaries are in creation order with item counts', () async {
      final b = await at(0, books);
      final m = await at(
        1,
        () => repo.createCollection(
          name: 'Filmler',
          template: CollectionTemplate.movie,
        ),
      );
      await repo.createItem(collectionId: b.id, title: 'Sefiller');
      await repo.createItem(
        collectionId: b.id,
        title: 'Kürk Mantolu Madonna',
        status: ItemStatus.done,
      );
      final deleted = await repo.createItem(collectionId: b.id, title: 'x');
      await repo.deleteItem(deleted.id);

      final summaries = await repo.watchCollections().first;
      expect(summaries.map((s) => s.collection.id), [b.id, m.id]);
      expect(summaries[0].itemCount, 2);
      expect(summaries[0].doneCount, 1);
      expect(summaries[1].itemCount, 0);
      expect(summaries[1].doneCount, 0);
      expect(await repo.getCollections(), [
        summaries[0].collection,
        summaries[1].collection,
      ]);
    });

    test('update renames; delete hides list and its items; restore', () async {
      final b = await books();
      final item = await repo.createItem(collectionId: b.id, title: 'Sefiller');

      await repo.updateCollection(b.copyWith(name: 'Kitaplar'));
      expect((await repo.watchCollection(b.id).first)!.name, 'Kitaplar');

      await repo.deleteCollection(b.id);
      expect(await repo.watchCollections().first, isEmpty);
      expect(await repo.watchCollection(b.id).first, isNull);
      expect(await repo.watchItem(item.id).first, isNull);
      expect(await repo.getItem(item.id), isNull);
      expect(await repo.getCollection(b.id), isNull);
      expect(await repo.getCollections(), isEmpty);
      expect(await itemTitles(b.id), isEmpty);

      await repo.restoreCollection(b.id);
      expect(await itemTitles(b.id), ['Sefiller']);
    });
  });

  group('items', () {
    late Collection b;
    setUp(() async => b = await books());

    test('create stores fields and defaults', () async {
      final item = await at(
        0,
        () => repo.createItem(
          collectionId: b.id,
          title: ' Sefiller ',
          subtitle: 'Victor Hugo',
          rating: 5,
          note: 'Uzun ama güzel',
          coverFile: 'abc.jpg',
        ),
      );
      expect(item.title, 'Sefiller');
      expect(item.subtitle, 'Victor Hugo');
      expect(item.status, ItemStatus.planned);
      expect(item.rating, 5);
      expect(item.coverFile, 'abc.jpg');
      expect(item.finishedAt, isNull);
      expect(item.createdAt, t0);
      expect(await repo.watchItem(item.id).first, item);
      expect(await repo.getItem(item.id), item);
      expect(await repo.getCollection(b.id), b);
    });

    test('creating as done stamps finishedAt', () async {
      final item = await at(
        0,
        () => repo.createItem(
          collectionId: b.id,
          title: 'Bitti',
          status: ItemStatus.done,
        ),
      );
      expect(item.finishedAt, t0);
    });

    test('finishedAt follows status changes', () async {
      final item = await at(
        0,
        () => repo.createItem(collectionId: b.id, title: 'Sefiller'),
      );

      await at(
        10,
        () => repo.updateItem(item.copyWith(status: ItemStatus.done)),
      );
      final done = (await repo.watchItem(item.id).first)!;
      expect(done.finishedAt, t0.add(const Duration(minutes: 10)));

      // Editing a done item keeps the original finish time.
      await at(20, () => repo.updateItem(done.copyWith(note: 'not')));
      expect(
        (await repo.watchItem(item.id).first)!.finishedAt,
        t0.add(const Duration(minutes: 10)),
      );

      await repo.updateItem(done.copyWith(status: ItemStatus.inProgress));
      expect((await repo.watchItem(item.id).first)!.finishedAt, isNull);
    });

    test('ratings outside 1–5 are rejected', () async {
      expect(
        () => repo.createItem(collectionId: b.id, title: 'x', rating: 0),
        throwsArgumentError,
      );
      expect(
        () => repo.createItem(collectionId: b.id, title: 'x', rating: 6),
        throwsArgumentError,
      );
      final item = await repo.createItem(collectionId: b.id, title: 'x');
      expect(
        () => repo.updateItem(item.copyWith(rating: 9)),
        throwsArgumentError,
      );
      await repo.updateItem(item.copyWith(rating: 3));
      expect((await repo.watchItem(item.id).first)!.rating, 3);
    });

    test('database CHECK also guards the rating', () async {
      expect(
        () => db
            .into(db.collectionItems)
            .insert(
              CollectionItemsCompanion.insert(
                collectionId: b.id,
                title: 'x',
                rating: const Value(7),
              ),
            ),
        throwsA(isA<SqliteException>()),
      );
    });

    test('items are most recently updated first; status filter', () async {
      final a = await at(
        0,
        () => repo.createItem(collectionId: b.id, title: 'A'),
      );
      await at(
        1,
        () => repo.createItem(
          collectionId: b.id,
          title: 'B',
          status: ItemStatus.inProgress,
        ),
      );
      expect(await itemTitles(b.id), ['B', 'A']);

      await at(2, () => repo.updateItem(a.copyWith(status: ItemStatus.done)));
      expect(await itemTitles(b.id), ['A', 'B']);
      expect(await itemTitles(b.id, status: ItemStatus.done), ['A']);
      expect(await itemTitles(b.id, status: ItemStatus.dropped), isEmpty);
    });

    test('items of other lists are not included', () async {
      final m = await repo.createCollection(
        name: 'Filmler',
        template: CollectionTemplate.movie,
      );
      await repo.createItem(collectionId: b.id, title: 'Kitap');
      await repo.createItem(collectionId: m.id, title: 'Film');
      expect(await itemTitles(b.id), ['Kitap']);
      expect(await itemTitles(m.id), ['Film']);
    });

    test('search matches title, subtitle and note (Turkish-aware)', () async {
      await repo.createItem(
        collectionId: b.id,
        title: 'Kürk Mantolu Madonna',
        subtitle: 'Sabahattin Ali',
      );
      await repo.createItem(
        collectionId: b.id,
        title: 'İnce Memed',
        note: 'Çukurova',
      );
      expect(await itemTitles(b.id, query: 'kurk'), ['Kürk Mantolu Madonna']);
      expect(await itemTitles(b.id, query: 'SABAHATTIN'), [
        'Kürk Mantolu Madonna',
      ]);
      expect(await itemTitles(b.id, query: 'cukurova ince'), ['İnce Memed']);
      expect(await itemTitles(b.id, query: 'madonna memed'), isEmpty);
    });

    test('delete and restore an item; row is soft-deleted and dirty', () async {
      final item = await repo.createItem(collectionId: b.id, title: 'x');
      await repo.deleteItem(item.id);
      expect(await itemTitles(b.id), isEmpty);
      final row = await (db.select(
        db.collectionItems,
      )..where((i) => i.id.equals(item.id))).getSingle();
      expect(row.deletedAt, isNotNull);
      expect(row.isDirty, isTrue);

      await repo.restoreItem(item.id);
      expect(await itemTitles(b.id), ['x']);
    });

    test('blank titles are rejected', () {
      expect(
        () => repo.createItem(collectionId: b.id, title: '  '),
        throwsArgumentError,
      );
    });
  });
}
