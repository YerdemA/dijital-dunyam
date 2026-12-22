import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/search_filter.dart';
import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/utils/search_text.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:dijital_dunyam/features/lists/domain/collection_repository.dart';
import 'package:drift/drift.dart';

class DriftCollectionRepository implements CollectionRepository {
  new(this._db);

  final AppDatabase _db;

  $CollectionsTable get _collections => _db.collections;
  $CollectionItemsTable get _items => _db.collectionItems;

  // ----------------------------------------------------------- collections

  @override
  Stream<List<CollectionSummary>> watchCollections() {
    final c = _collections;
    final i = _items;
    final itemCount = i.id.count();
    final doneCount = i.id.count(filter: i.status.equalsValue(ItemStatus.done));
    final query =
        _db.select(c).join([
            leftOuterJoin(
              i,
              i.collectionId.equalsExp(c.id) & i.deletedAt.isNull(),
            ),
          ])
          ..addColumns([itemCount, doneCount])
          ..where(c.deletedAt.isNull() & _db.inActiveProject(c.projectId))
          ..groupBy([c.id])
          ..orderBy([OrderingTerm.asc(c.createdAt), OrderingTerm.asc(c.id)]);
    return query.watch().map(
      (rows) => [
        for (final row in rows)
          CollectionSummary(
            collection: _toCollection(row.readTable(c)),
            itemCount: row.read(itemCount) ?? 0,
            doneCount: row.read(doneCount) ?? 0,
          ),
      ],
    );
  }

  @override
  Stream<Collection?> watchCollection(String id) =>
      (_db.select(_collections)..where(
            (c) =>
                c.id.equals(id) &
                c.deletedAt.isNull() &
                _db.inActiveProject(c.projectId),
          ))
          .watchSingleOrNull()
          .map((row) => row == null ? null : _toCollection(row));

  @override
  Future<List<Collection>> getCollections() async {
    final rows =
        await (_db.select(_collections)
              ..where(
                (c) => c.deletedAt.isNull() & _db.inActiveProject(c.projectId),
              )
              ..orderBy([
                (c) => OrderingTerm.asc(c.createdAt),
                (c) => OrderingTerm.asc(c.id),
              ]))
            .get();
    return [for (final row in rows) _toCollection(row)];
  }

  @override
  Future<Collection?> getCollection(String id) async {
    final row =
        await (_db.select(_collections)..where(
              (c) =>
                  c.id.equals(id) &
                  c.deletedAt.isNull() &
                  _db.inActiveProject(c.projectId),
            ))
            .getSingleOrNull();
    return row == null ? null : _toCollection(row);
  }

  @override
  Future<Collection> createCollection({
    required String name,
    required CollectionTemplate template,
  }) async {
    final now = nowUtc();
    final row = await _db
        .into(_collections)
        .insertReturning(
          CollectionsCompanion.insert(
            name: _validName(name),
            template: template,
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    return _toCollection(row);
  }

  @override
  Future<void> updateCollection(Collection collection) async {
    await (_db.update(
      _collections,
    )..where((c) => c.id.equals(collection.id))).write(
      CollectionsCompanion(
        name: Value(_validName(collection.name)),
        template: Value(collection.template),
        updatedAt: Value(nowUtc()),
        isDirty: const Value(true),
      ),
    );
  }

  @override
  Future<void> deleteCollection(String id) =>
      _setCollectionDeleted(id, nowUtc());

  @override
  Future<void> restoreCollection(String id) => _setCollectionDeleted(id, null);

  Future<void> _setCollectionDeleted(String id, DateTime? deletedAt) async {
    await (_db.update(_collections)..where((c) => c.id.equals(id))).write(
      CollectionsCompanion(
        deletedAt: Value(deletedAt),
        updatedAt: Value(nowUtc()),
        isDirty: const Value(true),
      ),
    );
  }

  // ----------------------------------------------------------------- items

  /// Live items whose list is live too.
  SimpleSelectStatement<$CollectionItemsTable, CollectionItemRow>
  _aliveItems() {
    final owner = _db.alias(_collections, 'owner');
    return _db.select(_items)..where(
      (i) =>
          i.deletedAt.isNull() &
          existsQuery(
            _db.select(owner)..where(
              (c) =>
                  c.id.equalsExp(i.collectionId) &
                  c.deletedAt.isNull() &
                  _db.inActiveProject(c.projectId),
            ),
          ),
    );
  }

  @override
  Stream<List<CollectionItem>> watchItems(
    String collectionId, {
    ItemStatus? status,
    String query = '',
  }) {
    final select = _aliveItems()
      ..where((i) => i.collectionId.equals(collectionId));
    if (status != null) select.where((i) => i.status.equalsValue(status));
    for (final term in SearchText.terms(query)) {
      select.where(
        (i) =>
            i.searchText.like(SearchText.likePattern(term), escapeChar: r'\'),
      );
    }
    select.orderBy([
      (i) => OrderingTerm.desc(i.updatedAt),
      (i) => OrderingTerm.asc(i.id),
    ]);
    return select.watch().map((rows) => rows.map(_toItem).toList());
  }

  @override
  Stream<List<CollectionItem>> searchItems(String query) {
    final where = searchFilter(_items.searchText, query);
    if (where == null) return Stream.value(const []);
    return (_aliveItems()
          ..where((_) => where)
          ..orderBy([
            (i) => OrderingTerm.desc(i.updatedAt),
            (i) => OrderingTerm.asc(i.id),
          ]))
        .watch()
        .map((rows) => rows.map(_toItem).toList());
  }

  @override
  Stream<CollectionItem?> watchItem(String id) =>
      (_aliveItems()..where((i) => i.id.equals(id))).watchSingleOrNull().map(
        (row) => row == null ? null : _toItem(row),
      );

  @override
  Future<CollectionItem?> getItem(String id) async {
    final row = await (_aliveItems()..where((i) => i.id.equals(id)))
        .getSingleOrNull();
    return row == null ? null : _toItem(row);
  }

  @override
  Future<CollectionItem> createItem({
    required String collectionId,
    required String title,
    String? subtitle,
    ItemStatus status = ItemStatus.planned,
    int? rating,
    String? note,
    String? coverFile,
  }) async {
    _checkRating(rating);
    final now = nowUtc();
    final row = await _db
        .into(_items)
        .insertReturning(
          CollectionItemsCompanion.insert(
            collectionId: collectionId,
            title: _validName(title),
            subtitle: Value(subtitle),
            status: Value(status),
            rating: Value(rating),
            note: Value(note),
            coverFile: Value(coverFile),
            finishedAt: Value(status == ItemStatus.done ? now : null),
            searchText: Value(SearchText.of([title, subtitle, note])),
            createdAt: Value(now),
            updatedAt: Value(now),
          ),
        );
    return _toItem(row);
  }

  @override
  Future<void> updateItem(CollectionItem item) async {
    _checkRating(item.rating);
    final now = nowUtc();
    await (_db.update(_items)..where((i) => i.id.equals(item.id))).write(
      CollectionItemsCompanion(
        collectionId: Value(item.collectionId),
        title: Value(_validName(item.title)),
        subtitle: Value(item.subtitle),
        status: Value(item.status),
        rating: Value(item.rating),
        note: Value(item.note),
        coverFile: Value(item.coverFile),
        finishedAt: Value(
          item.status == ItemStatus.done
              ? (item.finishedAt?.toUtc() ?? now)
              : null,
        ),
        searchText: Value(
          SearchText.of([item.title, item.subtitle, item.note]),
        ),
        updatedAt: Value(now),
        isDirty: const Value(true),
      ),
    );
  }

  @override
  Future<void> deleteItem(String id) => _setItemDeleted(id, nowUtc());

  @override
  Future<void> restoreItem(String id) => _setItemDeleted(id, null);

  Future<void> _setItemDeleted(String id, DateTime? deletedAt) async {
    await (_db.update(_items)..where((i) => i.id.equals(id))).write(
      CollectionItemsCompanion(
        deletedAt: Value(deletedAt),
        updatedAt: Value(nowUtc()),
        isDirty: const Value(true),
      ),
    );
  }

  // --------------------------------------------------------------- helpers

  static String _validName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Must not be blank');
    }
    return trimmed;
  }

  static void _checkRating(int? rating) {
    if (!ItemRating.isValid(rating)) {
      throw ArgumentError.value(
        rating,
        'rating',
        'Must be ${ItemRating.min}–${ItemRating.max} or null',
      );
    }
  }

  static Collection _toCollection(CollectionRow row) => Collection(
    id: row.id,
    name: row.name,
    template: row.template,
    createdAt: row.createdAt.toUtc(),
    updatedAt: row.updatedAt.toUtc(),
  );

  static CollectionItem _toItem(CollectionItemRow row) => CollectionItem(
    id: row.id,
    collectionId: row.collectionId,
    title: row.title,
    subtitle: row.subtitle,
    status: row.status,
    rating: row.rating,
    note: row.note,
    coverFile: row.coverFile,
    finishedAt: row.finishedAt?.toUtc(),
    createdAt: row.createdAt.toUtc(),
    updatedAt: row.updatedAt.toUtc(),
  );
}
