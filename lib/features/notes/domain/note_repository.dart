import 'package:dijital_dunyam/features/notes/domain/note.dart';

/// Notes and their tags. Every list is filtered `deletedAt IS NULL`.
abstract interface class NoteRepository {
  /// Pinned first, then most recently updated. [query] matches title, body
  /// and checklist text (Turkish-aware, all terms must match); [tagId]
  /// limits to notes carrying that tag.
  Stream<List<Note>> watchNotes({String query = '', String? tagId});

  Stream<Note?> watchNote(String id);

  Future<Note?> getNote(String id);

  Future<Note> createNote({
    String title = '',
    String body = '',
    NoteKind kind = NoteKind.text,
    List<ChecklistItem> checklist = const [],
    NoteColor? color,
    bool isPinned = false,
    Set<String> tagIds = const {},
  });

  /// Writes every field of [note] (including its tags).
  Future<void> updateNote(Note note);

  /// Soft delete; reversible with [restoreNote] ("Geri al").
  Future<void> deleteNote(String id);

  Future<void> restoreNote(String id);

  /// Alphabetical (Turkish-aware).
  Stream<List<Tag>> watchTags();

  /// Returns the existing tag when one with the same normalized name exists.
  Future<Tag> createTag(String name);

  /// Throws [TagNameTakenException] when another live tag has that name.
  Future<void> renameTag(String id, String name);

  /// Soft delete; the tag disappears from every note.
  Future<void> deleteTag(String id);

  Future<void> restoreTag(String id);
}

/// Another live tag already has the requested name.
class TagNameTakenException implements Exception {
  const new(this.name);

  final String name;

  @override
  String toString() => 'TagNameTakenException: $name';
}
