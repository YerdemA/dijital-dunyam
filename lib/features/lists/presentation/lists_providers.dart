import 'package:dijital_dunyam/features/lists/data/lists_providers.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'lists_providers.freezed.dart';
part 'lists_providers.g.dart';

/// Every live list with counts, in creation order.
@riverpod
Stream<List<CollectionSummary>> collectionSummaries(Ref ref) =>
    ref.watch(collectionRepositoryProvider).watchCollections();

/// One list (`null` when deleted).
@riverpod
Stream<Collection?> collection(Ref ref, String id) =>
    ref.watch(collectionRepositoryProvider).watchCollection(id);

@freezed
abstract class ItemsFilterState with _$ItemsFilterState {
  const factory({@Default('') String query, ItemStatus? status}) =
      _ItemsFilterState;
}

/// Search text and status filter of one list's screen.
@riverpod
class ItemsFilter extends _$ItemsFilter {
  @override
  ItemsFilterState build(String collectionId) => const ItemsFilterState();

  void setQuery(String query) => state = state.copyWith(query: query);

  void setStatus(ItemStatus? status) => state = state.copyWith(status: status);
}

/// Items of one list matching its [ItemsFilter].
@riverpod
Stream<List<CollectionItem>> filteredItems(Ref ref, String collectionId) {
  final filter = ref.watch(itemsFilterProvider(collectionId));
  return ref
      .watch(collectionRepositoryProvider)
      .watchItems(collectionId, status: filter.status, query: filter.query);
}
