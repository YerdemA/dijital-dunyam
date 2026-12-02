// Drift's CHECK idiom refers to the column getter inside its own definition.
// ignore_for_file: recursive_getters

import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:drift/drift.dart';

@DataClassName('CollectionRow')
class Collections extends Table with SyncColumns {
  TextColumn get name => text()();
  TextColumn get template => textEnum<CollectionTemplate>()();
}

@DataClassName('CollectionItemRow')
@TableIndex(name: 'collection_items_collection', columns: {#collectionId})
class CollectionItems extends Table with SyncColumns {
  TextColumn get collectionId => text().references(Collections, #id)();
  TextColumn get title => text()();
  TextColumn get subtitle => text().nullable()();
  TextColumn get status =>
      textEnum<ItemStatus>().withDefault(Constant(ItemStatus.planned.name))();
  IntColumn get rating => integer().nullable().check(
    rating.isNull() | rating.isBetweenValues(ItemRating.min, ItemRating.max),
  )();
  TextColumn get note => text().nullable()();
  TextColumn get coverFile => text().nullable()();
  DateTimeColumn get finishedAt => dateTime().nullable()();

  /// `SearchText.of(title, subtitle, note)`; see core/utils.
  TextColumn get searchText => text().withDefault(const Constant(''))();
}
