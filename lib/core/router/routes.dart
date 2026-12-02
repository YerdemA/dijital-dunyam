/// Route paths.
abstract final class AppRoutes {
  static const String today = '/today';
  static const String calendar = '/calendar';
  static const String routines = '/routines';
  static const String library = '/library';
  static const String settings = '/settings';

  /// Notes list (inside the Library tab).
  static const String notes = '$library/notes';

  /// Editor path segment for a note that does not exist yet.
  static const String newNoteId = 'new';

  /// Editor of a new note.
  static const String newNote = '$notes/$newNoteId';

  /// Editor of an existing note.
  static String note(String id) => '$notes/$id';
}
