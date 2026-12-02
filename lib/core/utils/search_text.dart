/// Turkish-aware, accent-insensitive search keys.
///
/// SQLite's `lower()` only folds ASCII, so `İ`/`I`/`ı` and `Ş`/`ş` would not
/// match. Instead every searchable record stores a normalized `searchText`
/// column, and queries are normalized the same way: Turkish lower-casing
/// (`I`→`ı`, `İ`→`i`), then folding to ASCII (`ı`→`i`, `ş`→`s`, …) so that
/// "sut" finds "Süt" and "ISTANBUL" finds "İstanbul".
abstract final class SearchText {
  static const Map<String, String> _fold = {
    'ı': 'i',
    'ğ': 'g',
    'ü': 'u',
    'ş': 's',
    'ö': 'o',
    'ç': 'c',
    'â': 'a',
    'î': 'i',
    'û': 'u',
    'é': 'e',
    'è': 'e',
    'ê': 'e',
    'ë': 'e',
    'á': 'a',
    'à': 'a',
    'ä': 'a',
    'ó': 'o',
    'ò': 'o',
    'í': 'i',
    'ú': 'u',
    'ñ': 'n',
  };

  static final RegExp _whitespace = RegExp(r'\s+');

  /// Normalized key for storing or matching. Empty for blank input.
  static String normalize(String input) {
    final lowered = input
        .replaceAll('I', 'ı')
        .replaceAll('İ', 'i')
        .toLowerCase();
    final buffer = StringBuffer();
    for (final rune in lowered.runes) {
      final ch = String.fromCharCode(rune);
      // U+0307 COMBINING DOT ABOVE: drop it.
      if (rune == 0x0307) continue;
      buffer.write(_fold[ch] ?? ch);
    }
    return buffer.toString().replaceAll(_whitespace, ' ').trim();
  }

  /// Joins several fields into one stored key.
  static String of(Iterable<String?> fields) => normalize(
    fields.whereType<String>().where((f) => f.trim().isNotEmpty).join(' '),
  );

  /// Query terms: every term must be found (AND), order does not matter.
  static List<String> terms(String query) {
    final n = normalize(query);
    return n.isEmpty ? const [] : n.split(' ');
  }

  /// `LIKE` pattern for one normalized term, with `\` as escape character.
  static String likePattern(String term) {
    final escaped = term
        .replaceAll(r'\', r'\\')
        .replaceAll('%', r'\%')
        .replaceAll('_', r'\_');
    return '%$escaped%';
  }
}
