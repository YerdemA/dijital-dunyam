/// Route paths.
abstract final class AppRoutes {
  static const String today = '/today';
  static const String calendar = '/calendar';
  static const String routines = '/routines';
  static const String library = '/library';
  static const String projects = '$library/projects';
  static String project(String id) => '$projects/$id';
  static const String settings = '/settings';

  /// Sign in / create an account (optional; builds with a cloud only).
  static const String signIn = '/sign-in';

  /// Privacy policy (Settings > Hakkında, sign-up screen).
  static const String privacy = '/privacy';

  /// Release notes ("Yenilikler"; Settings > About).
  static const String whatsNew = '/whats-new';

  /// Upcoming public holidays and religious days (calendar toolbar).
  static const String holidays = '$calendar/holidays';

  /// First-launch introduction.
  static const String welcome = '/welcome';

  /// Global search (full screen, over the tabs).
  static const String search = '/search';

  /// Notes list (inside the Library tab).
  static const String notes = '$library/notes';

  /// Editor path segment for a note that does not exist yet.
  static const String newNoteId = 'new';

  /// Editor of a new note.
  static const String newNote = '$notes/$newNoteId';

  /// Editor of an existing note.
  static String note(String id) => '$notes/$id';

  /// Routine form path segment for a routine that does not exist yet.
  static const String newRoutineId = 'new';

  /// Routine form (full screen).
  static String routine(String id) => '$routines/$id';

  /// Routine form for a new routine.
  static const String newRoutine = '$routines/$newRoutineId';

  /// Lists overview (inside the Library tab).
  static const String lists = '$library/lists';

  /// Items of one list.
  static String collection(String id) => '$lists/$id';

  /// Item form path segment for an item that does not exist yet.
  static const String newItemId = 'new';

  /// Form of a new item in [collectionId].
  static String newItem(String collectionId) =>
      '${collection(collectionId)}/items/$newItemId';

  /// Form of an existing item.
  static String item(String collectionId, String id) =>
      '${collection(collectionId)}/items/$id';

  /// Tables (inside the Library tab).
  static const String tables = '$library/tables';

  /// Editor of a table (full screen).
  static String table(String id) => '$tables/$id';

  /// Diagrams (inside the Library tab).
  static const String diagrams = '$library/diagrams';

  /// Editor of a diagram (full screen).
  static String diagram(String id) => '$diagrams/$id';

  /// Tasks (inside the Library tab).
  static const String tasks = '$library/tasks';

  /// Task form path segment for a task that does not exist yet.
  static const String newTaskId = 'new';

  /// Query parameter of the task form: due date of a new task.
  static const String taskDateParam = 'date';

  /// Task form (full screen; reachable from Library, Today and Calendar).
  static String task(String id) => '/tasks/$id';

  /// Form of a new task, due on [day] (a floating date) when given.
  static String newTask({DateTime? day}) => day == null
      ? '/tasks/$newTaskId'
      : '/tasks/$newTaskId?$taskDateParam='
            '${day.toIso8601String().substring(0, 10)}';

  /// People with birthdays (inside the Library tab).
  static const String people = '$library/people';

  /// Picking birthdays from the phone's address book (Android).
  static const String importContacts = '$people/import';

  /// Person form path segment for a person who does not exist yet.
  static const String newPersonId = 'new';

  /// Person form (full screen; reachable from Library and Calendar).
  static String person(String id) => '/people/$id';

  /// Person form for a new person.
  static const String newPerson = '/people/$newPersonId';

  /// Event form path segment for an event that does not exist yet.
  static const String newEventId = 'new';

  /// Query parameters of the event form.
  static const String eventDateParam = 'date';
  static const String eventOccurrenceParam = 'occurrence';
  static const String eventMinuteParam = 'minute';

  /// Form of a new event on [day] (a floating date), starting at [minute]
  /// of the day when given.
  static String newEvent(DateTime day, {int? minute}) =>
      '$calendar/events/$newEventId?$eventDateParam='
      '${day.toIso8601String().substring(0, 10)}'
      '${minute == null ? '' : '&$eventMinuteParam=$minute'}';

  /// Form of an existing event, opened from the occurrence starting at
  /// [occurrence] (enables "delete only this").
  static String event(String id, {DateTime? occurrence}) => Uri(
    path: '$calendar/events/$id',
    queryParameters: occurrence == null
        ? null
        : {eventOccurrenceParam: occurrence.toUtc().toIso8601String()},
  ).toString();
}
