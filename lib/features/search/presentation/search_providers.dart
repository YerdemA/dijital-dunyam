import 'package:dijital_dunyam/core/utils/search_text.dart';
import 'package:dijital_dunyam/features/birthdays/data/birthdays_providers.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:dijital_dunyam/features/calendar/data/calendar_providers.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/diagrams/data/diagrams_providers.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';
import 'package:dijital_dunyam/features/lists/data/lists_providers.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:dijital_dunyam/features/notes/data/notes_providers.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/routines/data/routines_providers.dart';
import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:dijital_dunyam/features/tables/data/tables_providers.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tasks/data/tasks_providers.dart';
import 'package:dijital_dunyam/features/tasks/domain/task.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'search_providers.g.dart';

/// Everything matching one global search query, by module.
typedef SearchResults = ({
  List<Note> notes,
  List<Task> tasks,
  List<Event> events,
  List<Routine> routines,
  List<Person> people,
  List<CollectionItem> items,
  List<Grid> grids,
  List<Diagram> diagrams,

  /// List id → name (subtitles of [items]).
  Map<String, String> listNames,
});

extension SearchResultsCount on SearchResults {
  int get total =>
      notes.length +
      tasks.length +
      events.length +
      routines.length +
      people.length +
      items.length +
      grids.length +
      diagrams.length;
}

@riverpod
Stream<List<Note>> searchNotes(Ref ref, String query) =>
    SearchText.terms(query).isEmpty
    ? Stream.value(const [])
    : ref.watch(noteRepositoryProvider).watchNotes(query: query);

@riverpod
Stream<List<Task>> searchTasks(Ref ref, String query) =>
    ref.watch(taskRepositoryProvider).searchTasks(query);

@riverpod
Stream<List<Event>> searchEvents(Ref ref, String query) =>
    ref.watch(eventRepositoryProvider).searchEvents(query);

@riverpod
Stream<List<Routine>> searchRoutines(Ref ref, String query) =>
    ref.watch(routineRepositoryProvider).searchRoutines(query);

@riverpod
Stream<List<Person>> searchPeople(Ref ref, String query) =>
    ref.watch(personRepositoryProvider).searchPeople(query);

@riverpod
Stream<List<CollectionItem>> searchItems(Ref ref, String query) =>
    ref.watch(collectionRepositoryProvider).searchItems(query);

@riverpod
Stream<List<Grid>> searchGrids(Ref ref, String query) =>
    ref.watch(gridRepositoryProvider).searchGrids(query);

@riverpod
Stream<List<Diagram>> searchDiagrams(Ref ref, String query) =>
    ref.watch(diagramRepositoryProvider).searchDiagrams(query);

/// List id → name, for item subtitles.
@riverpod
Stream<Map<String, String>> searchListNames(Ref ref) => ref
    .watch(collectionRepositoryProvider)
    .watchCollections()
    .map(
      (lists) => {for (final s in lists) s.collection.id: s.collection.name},
    );

/// All groups of [query] once every module has answered (`null` while any
/// is loading). Errors are rethrown.
SearchResults? searchResults(WidgetRef ref, String query) {
  final parts = (
    ref.watch(searchNotesProvider(query)),
    ref.watch(searchEventsProvider(query)),
    ref.watch(searchRoutinesProvider(query)),
    ref.watch(searchPeopleProvider(query)),
    ref.watch(searchItemsProvider(query)),
    ref.watch(searchGridsProvider(query)),
    ref.watch(searchListNamesProvider),
    ref.watch(searchTasksProvider(query)),
    ref.watch(searchDiagramsProvider(query)),
  );
  return switch (parts) {
    (
      AsyncData(value: final notes),
      AsyncData(value: final events),
      AsyncData(value: final routines),
      AsyncData(value: final people),
      AsyncData(value: final items),
      AsyncData(value: final grids),
      AsyncData(value: final listNames),
      AsyncData(value: final tasks),
      AsyncData(value: final diagrams),
    ) =>
      (
        notes: notes,
        tasks: tasks,
        events: events,
        routines: routines,
        people: people,
        items: items,
        grids: grids,
        diagrams: diagrams,
        listNames: listNames,
      ),
    _ => null,
  };
}
