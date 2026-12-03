import 'package:dijital_dunyam/core/utils/image_refs.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';

/// A note as a stand-alone Markdown file.
abstract final class NoteExport {
  /// The title as a heading, then the text (checklists as to-do boxes).
  /// Pictures live in the app's store, so each becomes [imagePlaceholder].
  static String markdown(Note note, {required String imagePlaceholder}) {
    final body = note
        .toText()
        .body
        .replaceAllMapped(ImageRefs.pattern, (_) => '_${imagePlaceholder}_')
        .trimRight();
    final title = note.title.trim();
    return [
      if (title.isNotEmpty) '# $title',
      if (body.isNotEmpty) body,
    ].join('\n\n');
  }
}
