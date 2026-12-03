/// Pictures inside note text: `![](image:<file>)`, where `<file>` is a name
/// in the image store (the same store, sync and backup as list covers).
abstract final class ImageRefs {
  /// A whole picture reference; group 1 is the file name.
  static final RegExp pattern = RegExp(
    r'!\[[^\]\n]*\]\(image:([A-Za-z0-9._-]+)\)',
  );

  /// File names [text] refers to.
  static Set<String> inText(String text) => {
    for (final m in pattern.allMatches(text)) m[1]!,
  };

  /// The reference written into a note.
  static String markdown(String fileName) => '![](image:$fileName)';
}
