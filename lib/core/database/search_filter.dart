import 'package:dijital_dunyam/core/utils/search_text.dart';
import 'package:drift/drift.dart';

/// `WHERE` part matching every term of [query] in a normalized `searchText`
/// [column] (Turkish-insensitive; see [SearchText]). `null` for a blank query.
Expression<bool>? searchFilter(Expression<String> column, String query) {
  Expression<bool>? where;
  for (final term in SearchText.terms(query)) {
    final like = column.like(SearchText.likePattern(term), escapeChar: r'\');
    where = where == null ? like : where & like;
  }
  return where;
}
