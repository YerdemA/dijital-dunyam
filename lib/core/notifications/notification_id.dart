import 'dart:convert';

/// Deterministic notification id from a source key and the occurrence time.
///
/// The same (source, minute) always maps to the same id, so updating or
/// deleting a source cancels exactly its own notifications. `String.hashCode`
/// is not stable across runs, hence FNV-1a (32-bit) over UTF-8, masked to a
/// positive 31-bit int (Android requires a Java `int`).
int notificationId(String sourceKey, DateTime fireAtUtc) {
  final t = fireAtUtc.toUtc();
  final stamp =
      '${t.year.toString().padLeft(4, '0')}'
      '${_two(t.month)}${_two(t.day)}${_two(t.hour)}${_two(t.minute)}';
  return fnv1a32('$sourceKey@$stamp') & 0x7fffffff;
}

/// FNV-1a 32-bit hash.
int fnv1a32(String input) {
  var hash = 0x811c9dc5;
  for (final byte in utf8.encode(input)) {
    hash ^= byte;
    hash = (hash * 0x01000193) & 0xffffffff;
  }
  return hash;
}

String _two(int v) => v.toString().padLeft(2, '0');
