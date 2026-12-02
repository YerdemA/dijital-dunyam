import 'package:dijital_dunyam/features/notes/data/notes_providers.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'notes_providers.freezed.dart';
part 'notes_providers.g.dart';

@freezed
abstract class NotesFilterState with _$NotesFilterState {
  const factory({@Default('') String query, String? tagId}) = _NotesFilterState;
}

/// Search text and selected tag of the notes screen.
@riverpod
class NotesFilter extends _$NotesFilter {
  @override
  NotesFilterState build() => const NotesFilterState();

  void setQuery(String query) => state = state.copyWith(query: query);

  void setTag(String? tagId) => state = state.copyWith(tagId: tagId);
}

/// Notes matching [NotesFilter] (pinned first).
@riverpod
Stream<List<Note>> filteredNotes(Ref ref) {
  final filter = ref.watch(notesFilterProvider);
  return ref
      .watch(noteRepositoryProvider)
      .watchNotes(query: filter.query, tagId: filter.tagId);
}

/// Every live tag, alphabetical.
@riverpod
Stream<List<Tag>> noteTags(Ref ref) =>
    ref.watch(noteRepositoryProvider).watchTags();

/// Number of live notes (library hub).
@riverpod
Stream<int> noteCount(Ref ref) =>
    ref.watch(noteRepositoryProvider).watchNotes().map((n) => n.length);
