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
}
