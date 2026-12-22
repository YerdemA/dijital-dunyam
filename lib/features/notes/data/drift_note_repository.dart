import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/utils/search_text.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/notes/domain/note_markdown.dart';
import 'package:dijital_dunyam/features/notes/domain/note_repository.dart';
import 'package:drift/drift.dart';

class DriftNoteRepository implements NoteRepository {
  new(this._db);

  final AppDatabase _db;

  $NotesTable get _notes => _db.notes;
  $TagsTable get _tags => _db.tags;
  $NoteTagsTable get _links => _db.noteTags;

  // ---------------------------------------------------------------- notes

  /// Notes joined with their live tags. Watching it also re-emits when links
  /// or tags change (all three tables are part of the query).
  JoinedSelectStatement<HasResultSet, dynamic> _notesQuery({
    String? id,
    String query = '',
    String? tagId,
  }) {
    final n = _notes;
    final select = _db.select(n).join([
      leftOuterJoin(
        _links,
        _links.noteId.equalsExp(n.id) & _links.deletedAt.isNull(),
      ),
      leftOuterJoin(
        _tags,
        _tags.id.equalsExp(_links.tagId) & _tags.deletedAt.isNull(),
      ),
    ]);

    var where = n.deletedAt.isNull() & _db.inActiveProject(n.projectId);
    if (id != null) where &= n.id.equals(id);
    for (final term in SearchText.terms(query)) {
      where &= n.searchText.like(
        SearchText.likePattern(term),
        escapeChar: r'\',
      );
    }
    if (tagId != null) {
      final filter = _db.alias(_links, 'tag_filter');
      where &= existsQuery(
        _db.select(filter)..where(
          (f) =>
              f.noteId.equalsExp(n.id) &
              f.tagId.equals(tagId) &
              f.deletedAt.isNull(),
        ),
      );
    }
    select
      ..where(where)
      ..orderBy([
        OrderingTerm.desc(n.isPinned),
        OrderingTerm.desc(n.updatedAt),
        OrderingTerm.asc(n.id),
      ]);
    return select;
  }

  /// Groups joined rows (one per note-tag pair) back into notes, in order.
  List<Note> _group(List<TypedResult> rows) {
    final byId = <String, (NoteRow, Set<String>)>{};
    for (final row in rows) {
      final note = row.readTable(_notes);
      final entry = byId.putIfAbsent(note.id, () => (note, <String>{}));
      final tag = row.readTableOrNull(_tags);
      if (tag != null) entry.$2.add(tag.id);
    }
    return [for (final (row, tags) in byId.values) _toNote(row, tags)];
  }

  @override
  Stream<List<Note>> watchNotes({String query = '', String? tagId}) =>
      _notesQuery(query: query, tagId: tagId).watch().map(_group);

  @override
  Stream<Note?> watchNote(String id) =>
      _notesQuery(id: id).watch().map((rows) => _group(rows).firstOrNull);

  @override
  Future<Note?> getNote(String id) async =>
      _group(await _notesQuery(id: id).get()).firstOrNull;

  @override
  Future<Note> createNote({
    String title = '',
    String body = '',
    NoteKind kind = NoteKind.text,
    List<ChecklistItem> checklist = const [],
    NoteColor? color,
    bool isPinned = false,
    Set<String> tagIds = const {},
  }) {
    return _db.transaction(() async {
      final now = nowUtc();
      final row = await _db
          .into(_notes)
          .insertReturning(
            NotesCompanion.insert(
              title: Value(title),
              body: Value(body),
              kind: Value(kind),
              checklist: Value(checklist),
              color: Value(color),
              isPinned: Value(isPinned),
              searchText: Value(_searchText(title, body, checklist)),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      await _setTags(row.id, tagIds, now);
      return (await getNote(row.id))!;
    });
  }

  @override
  Future<void> updateNote(Note note) {
    return _db.transaction(() async {
      final now = nowUtc();
      await (_db.update(_notes)..where((n) => n.id.equals(note.id))).write(
        NotesCompanion(
          title: Value(note.title),
          body: Value(note.body),
          kind: Value(note.kind),
          checklist: Value(note.checklist),
          color: Value(note.color),
          isPinned: Value(note.isPinned),
          searchText: Value(_searchText(note.title, note.body, note.checklist)),
          updatedAt: Value(now),
          isDirty: const Value(true),
        ),
      );
      await _setTags(note.id, note.tagIds, now);
    });
  }

  /// Makes the live links of [noteId] exactly [tagIds]: revives soft-deleted
  /// rows, soft-deletes removed ones, inserts the rest.
  Future<void> _setTags(String noteId, Set<String> tagIds, DateTime now) async {
    final existing = await (_db.select(
      _links,
    )..where((l) => l.noteId.equals(noteId))).get();
    final byTag = {for (final l in existing) l.tagId: l};

    for (final link in existing) {
      final wanted = tagIds.contains(link.tagId);
      final alive = link.deletedAt == null;
      if (wanted != alive) {
        await (_db.update(_links)..where((l) => l.id.equals(link.id))).write(
          NoteTagsCompanion(
            deletedAt: Value(wanted ? null : now),
            updatedAt: Value(now),
            isDirty: const Value(true),
          ),
        );
      }
    }
    for (final tagId in tagIds.difference(byTag.keys.toSet())) {
      await _db
          .into(_links)
          .insert(
            NoteTagsCompanion.insert(
              noteId: noteId,
              tagId: tagId,
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
    }
  }

  @override
  Future<void> deleteNote(String id) => _setNoteDeleted(id, nowUtc());

  @override
  Future<void> restoreNote(String id) => _setNoteDeleted(id, null);

  Future<void> _setNoteDeleted(String id, DateTime? deletedAt) async {
    await (_db.update(_notes)..where((n) => n.id.equals(id))).write(
      NotesCompanion(
        deletedAt: Value(deletedAt),
        updatedAt: Value(nowUtc()),
        isDirty: const Value(true),
      ),
    );
  }

  // ----------------------------------------------------------------- tags

  @override
  Stream<List<Tag>> watchTags() =>
      (_db.select(_tags)
            ..where(
              (t) => t.deletedAt.isNull() & _db.inActiveProject(t.projectId),
            )
            ..orderBy([(t) => OrderingTerm.asc(t.nameKey)]))
          .watch()
          .map((rows) => rows.map(_toTag).toList());

  @override
  Future<Tag> createTag(String name) {
    final trimmed = _validTagName(name);
    final key = SearchText.normalize(trimmed);
    return _db.transaction(() async {
      final now = nowUtc();
      final sameKey =
          await (_db.select(_tags)..where(
                (t) => t.nameKey.equals(key) & _db.inActiveProject(t.projectId),
              ))
              .get();
      final alive = sameKey.where((t) => t.deletedAt == null).firstOrNull;
      if (alive != null) return _toTag(alive);

      final deleted = sameKey.firstOrNull;
      if (deleted != null) {
        // Re-creating a deleted tag brings it (and its note links) back.
        await (_db.update(_tags)..where((t) => t.id.equals(deleted.id))).write(
          TagsCompanion(
            name: Value(trimmed),
            deletedAt: const Value(null),
            updatedAt: Value(now),
            isDirty: const Value(true),
          ),
        );
        final row = await (_db.select(
          _tags,
        )..where((t) => t.id.equals(deleted.id))).getSingle();
        return _toTag(row);
      }

      final row = await _db
          .into(_tags)
          .insertReturning(
            TagsCompanion.insert(
              name: trimmed,
              nameKey: key,
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      return _toTag(row);
    });
  }

  @override
  Future<void> renameTag(String id, String name) {
    final trimmed = _validTagName(name);
    final key = SearchText.normalize(trimmed);
    return _db.transaction(() async {
      final clash =
          await (_db.select(_tags)..where(
                (t) =>
                    t.nameKey.equals(key) &
                    t.id.isNotValue(id) &
                    t.deletedAt.isNull() &
                    _db.inActiveProject(t.projectId),
              ))
              .getSingleOrNull();
      if (clash != null) {
        throw TagNameTakenException(trimmed);
      }
      await (_db.update(_tags)..where((t) => t.id.equals(id))).write(
        TagsCompanion(
          name: Value(trimmed),
          nameKey: Value(key),
          updatedAt: Value(nowUtc()),
          isDirty: const Value(true),
        ),
      );
    });
  }

  @override
  Future<void> deleteTag(String id) => _setTagDeleted(id, nowUtc());

  @override
  Future<void> restoreTag(String id) => _setTagDeleted(id, null);

  Future<void> _setTagDeleted(String id, DateTime? deletedAt) async {
    await (_db.update(_tags)..where((t) => t.id.equals(id))).write(
      TagsCompanion(
        deletedAt: Value(deletedAt),
        updatedAt: Value(nowUtc()),
        isDirty: const Value(true),
      ),
    );
  }

  // -------------------------------------------------------------- helpers

  static String _validTagName(String name) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) {
      throw ArgumentError.value(name, 'name', 'Tag name must not be blank');
    }
    return trimmed;
  }

  static String _searchText(
    String title,
    String body,
    List<ChecklistItem> checklist,
  ) => SearchText.of([
    title,
    NoteMarkdown.plain(body),
    ...checklist.map((i) => i.text),
  ]);

  static Note _toNote(NoteRow row, Set<String> tagIds) => Note(
    id: row.id,
    title: row.title,
    body: row.body,
    kind: row.kind,
    checklist: row.checklist,
    color: row.color,
    isPinned: row.isPinned,
    tagIds: tagIds,
    createdAt: row.createdAt.toUtc(),
    updatedAt: row.updatedAt.toUtc(),
  );

  static Tag _toTag(TagRow row) => Tag(
    id: row.id,
    name: row.name,
    createdAt: row.createdAt.toUtc(),
    updatedAt: row.updatedAt.toUtc(),
  );
}
