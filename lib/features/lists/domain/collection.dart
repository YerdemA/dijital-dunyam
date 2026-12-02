import 'package:freezed_annotation/freezed_annotation.dart';

part 'collection.freezed.dart';

/// What a list holds; drives icons and status wording ("Okuyorum" vs
/// "İzliyorum"). Stored by name — never rename values without a migration.
enum CollectionTemplate { book, movie, series, game, custom }

/// Progress of one item. Stored by name — never rename values without a
/// migration.
enum ItemStatus { planned, inProgress, done, dropped }

/// A user list (e.g. "Okuma listem").
@freezed
abstract class Collection with _$Collection {
  const factory({
    required String id,
    required String name,
    required CollectionTemplate template,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) = _Collection;
}

/// A list row with numbers the overview needs.
@freezed
abstract class CollectionSummary with _$CollectionSummary {
  const factory({
    required Collection collection,
    required int itemCount,
    required int doneCount,
  }) = _CollectionSummary;
}

@freezed
abstract class CollectionItem with _$CollectionItem {
  const factory({
    required String id,
    required String collectionId,
    required String title,
    required DateTime createdAt,
    required DateTime updatedAt,

    /// Author, director, studio...
    String? subtitle,
    @Default(ItemStatus.planned) ItemStatus status,

    /// 1–5, `null` = not rated.
    int? rating,
    String? note,

    /// File name inside the app's cover directory (never an absolute path,
    /// so the data stays valid if the app folder moves).
    String? coverFile,

    /// UTC. Set automatically when the status becomes [ItemStatus.done].
    DateTime? finishedAt,
  }) = _CollectionItem;
}

/// Allowed rating range.
abstract final class ItemRating {
  static const int min = 1;
  static const int max = 5;

  static bool isValid(int? rating) =>
      rating == null || (rating >= min && rating <= max);
}
