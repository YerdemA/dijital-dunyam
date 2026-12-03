import 'package:dijital_dunyam/features/lists/domain/collection.dart';

/// Lists and their items. Every result is filtered `deletedAt IS NULL`;
/// items of a deleted list are hidden with it (and come back on restore).
abstract interface class CollectionRepository {
  /// In creation order (stable), with item counts.
  Stream<List<CollectionSummary>> watchCollections();

  /// One-shot list of live lists, in creation order.
  Future<List<Collection>> getCollections();

  Stream<Collection?> watchCollection(String id);

  Future<Collection?> getCollection(String id);

  Future<Collection> createCollection({
    required String name,
    required CollectionTemplate template,
  });

  Future<void> updateCollection(Collection collection);

  Future<void> deleteCollection(String id);

  Future<void> restoreCollection(String id);

  /// Items of one list, most recently updated first. [status] filters;
  /// [query] matches title, subtitle and note (Turkish-aware, all terms).
  Stream<List<CollectionItem>> watchItems(
    String collectionId, {
    ItemStatus? status,
    String query = '',
  });

  Stream<CollectionItem?> watchItem(String id);

  /// Items of every list whose title, subtitle or note matches every term of
  /// [query], latest changed first; empty for a blank query.
  Stream<List<CollectionItem>> searchItems(String query);

  Future<CollectionItem?> getItem(String id);

  /// Throws [ArgumentError] for a rating outside [ItemRating].
  Future<CollectionItem> createItem({
    required String collectionId,
    required String title,
    String? subtitle,
    ItemStatus status = ItemStatus.planned,
    int? rating,
    String? note,
    String? coverFile,
  });

  /// Writes every field. Moving to [ItemStatus.done] stamps `finishedAt`
  /// (unless already set); moving away from done clears it.
  Future<void> updateItem(CollectionItem item);

  Future<void> deleteItem(String id);

  Future<void> restoreItem(String id);
}
