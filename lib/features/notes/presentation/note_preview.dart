import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/notes/domain/note_markdown.dart';

/// Heading and one-line preview of a note in a list ([Note.title], else its
/// first line; `null` heading = untitled).
({String? heading, String? detail}) notePreview(Note note) {
  final lines = [
    ...NoteMarkdown.plain(note.body).split('\n'),
    for (final item in note.checklist) item.text,
  ].map((l) => l.trim()).where((l) => l.isNotEmpty).toList();
  final title = note.title.trim();
  if (title.isNotEmpty) {
    return (heading: title, detail: lines.isEmpty ? null : lines.first);
  }
  return switch (lines) {
    [] => (heading: null, detail: null),
    [final first] => (heading: first, detail: null),
    [final first, final second, ...] => (heading: first, detail: second),
  };
}
