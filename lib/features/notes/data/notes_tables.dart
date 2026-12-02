import 'dart:convert';

import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:drift/drift.dart';

@DataClassName('NoteRow')
class Notes extends Table with SyncColumns {
  TextColumn get title => text().withDefault(const Constant(''))();
  TextColumn get body => text().withDefault(const Constant(''))();
  TextColumn get kind =>
      textEnum<NoteKind>().withDefault(Constant(NoteKind.text.name))();
  TextColumn get checklist => text()
      .map(const ChecklistConverter())
      .withDefault(const Constant('[]'))();
  TextColumn get color => textEnum<NoteColor>().nullable()();
  BoolColumn get isPinned => boolean().withDefault(const Constant(false))();

  /// `SearchText.of(title, body, checklist texts)`; see core/utils.
  TextColumn get searchText => text().withDefault(const Constant(''))();
}

@DataClassName('TagRow')
class Tags extends Table with SyncColumns {
  TextColumn get name => text()();

  /// `SearchText.normalize(name)`: duplicate check and sorting.
  TextColumn get nameKey => text()();
}

/// Note ↔ tag link. Re-adding a removed tag revives the soft-deleted row, so
/// (noteId, tagId) stays unique.
@DataClassName('NoteTagRow')
class NoteTags extends Table with SyncColumns {
  TextColumn get noteId => text().references(Notes, #id)();
  TextColumn get tagId => text().references(Tags, #id)();

  @override
  List<Set<Column<Object>>> get uniqueKeys => [
    {noteId, tagId},
  ];
}

/// `List<ChecklistItem>` ⇄ JSON text.
class ChecklistConverter extends TypeConverter<List<ChecklistItem>, String> {
  const new();

  @override
  List<ChecklistItem> fromSql(String fromDb) => [
    for (final e in jsonDecode(fromDb) as List<Object?>)
      ChecklistItem.fromJson(e! as Map<String, Object?>),
  ];

  @override
  String toSql(List<ChecklistItem> value) =>
      jsonEncode([for (final i in value) i.toJson()]);
}
