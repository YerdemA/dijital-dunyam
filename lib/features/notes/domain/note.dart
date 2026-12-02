import 'package:freezed_annotation/freezed_annotation.dart';

part 'note.freezed.dart';
part 'note.g.dart';

/// Stored by name — never rename values without a migration.
enum NoteKind { text, checklist }

/// Note background color, resolved per theme style in the UI. Stored by
/// name — never rename values without a migration.
enum NoteColor { yellow, orange, red, pink, purple, blue, teal, green, grey }

/// One line of a checklist note. Stored as JSON inside the note row, so the
/// note syncs as a whole.
@freezed
abstract class ChecklistItem with _$ChecklistItem {
  const factory({
    required String id,
    @Default('') String text,
    @Default(false) bool done,
  }) = _ChecklistItem;

  factory fromJson(Map<String, Object?> json) => _$ChecklistItemFromJson(json);
}

@freezed
abstract class Note with _$Note {
  const factory({
    required String id,
    required DateTime createdAt,
    required DateTime updatedAt,
    @Default('') String title,
    @Default('') String body,
    @Default(NoteKind.text) NoteKind kind,
    @Default(<ChecklistItem>[]) List<ChecklistItem> checklist,
    NoteColor? color,
    @Default(false) bool isPinned,
    @Default(<String>{}) Set<String> tagIds,
  }) = _Note;

  const new _();

  /// Nothing worth keeping (a new note closed without typing is discarded).
  bool get isBlank =>
      title.trim().isEmpty &&
      body.trim().isEmpty &&
      checklist.every((i) => i.text.trim().isEmpty);

  /// Checklist with one unchecked item per non-blank body line.
  /// [newId] creates checklist item ids.
  Note toChecklist(String Function() newId) {
    if (kind == NoteKind.checklist) return this;
    return copyWith(
      kind: NoteKind.checklist,
      body: '',
      checklist: [
        for (final line in body.split('\n'))
          if (line.trim().isNotEmpty)
            ChecklistItem(id: newId(), text: line.trim()),
      ],
    );
  }

  /// Plain text with one line per non-blank checklist item (checked state
  /// is dropped).
  Note toText() {
    if (kind == NoteKind.text) return this;
    return copyWith(
      kind: NoteKind.text,
      checklist: const [],
      body: checklist
          .map((i) => i.text.trim())
          .where((t) => t.isNotEmpty)
          .join('\n'),
    );
  }
}

@freezed
abstract class Tag with _$Tag {
  const factory({
    required String id,
    required String name,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) = _Tag;
}
