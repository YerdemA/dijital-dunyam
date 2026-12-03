import 'package:flutter/services.dart';

/// Line formats the toolbar can put at the start of lines.
enum MdLineFormat { heading, bullet, ordered, task, quote }

/// Pure text edits behind the note toolbar (no widgets; unit tested).
abstract final class MarkdownEditing {
  static final RegExp _prefix = RegExp(
    r'^(\s*)(#{1,6}\s+|[-*+]\s+\[[ xX]\]\s+|[-*+]\s+|\d{1,9}[.)]\s+|>\s?)?',
  );

  /// Wraps the selection in [marker] (`**`, `_`, `~~`, `` ` ``), or unwraps
  /// it when it already is. Without a selection the cursor lands between
  /// the two markers.
  static TextEditingValue toggleWrap(TextEditingValue value, String marker) {
    final text = value.text;
    final sel = _selection(value);
    final start = sel.start;
    final end = sel.end;
    final selected = text.substring(start, end);
    final m = marker.length;

    // **[word]** → word
    if (start >= m &&
        end + m <= text.length &&
        text.substring(start - m, start) == marker &&
        text.substring(end, end + m) == marker) {
      return TextEditingValue(
        text: text
            .replaceRange(end, end + m, '')
            .replaceRange(start - m, start, ''),
        selection: TextSelection(baseOffset: start - m, extentOffset: end - m),
      );
    }
    // [**word**] → word
    if (selected.length >= 2 * m &&
        selected.startsWith(marker) &&
        selected.endsWith(marker)) {
      final inner = selected.substring(m, selected.length - m);
      return TextEditingValue(
        text: text.replaceRange(start, end, inner),
        selection: TextSelection(
          baseOffset: start,
          extentOffset: start + inner.length,
        ),
      );
    }
    return TextEditingValue(
      text: text.replaceRange(start, end, '$marker$selected$marker'),
      selection: selected.isEmpty
          ? TextSelection.collapsed(offset: start + m)
          : TextSelection(baseOffset: start + m, extentOffset: end + m),
    );
  }

  /// Applies [format] to every line touched by the selection; a second tap
  /// removes it. Headings cycle `#` → `##` → `###` → none.
  static TextEditingValue toggleLines(
    TextEditingValue value,
    MdLineFormat format,
  ) {
    final text = value.text;
    final sel = _selection(value);
    final first = _lineStart(text, sel.start);
    var last = text.indexOf('\n', sel.end);
    if (last < 0) last = text.length;
    final lines = text.substring(first, last).split('\n');

    final allHave = lines.every((l) => _has(l, format));
    var number = 0;
    final changed = [
      for (final line in lines)
        () {
          final match = _prefix.firstMatch(line)!;
          final indent = match[1]!;
          final current = match[2] ?? '';
          final body = line.substring(match.end);
          if (format == MdLineFormat.heading) {
            final level = RegExp('^#+').firstMatch(current)?[0]!.length ?? 0;
            final next = level >= 3 ? 0 : level + 1;
            return next == 0 ? '$indent$body' : '$indent${'#' * next} $body';
          }
          if (allHave) return '$indent$body';
          number++;
          final prefix = switch (format) {
            MdLineFormat.bullet => '- ',
            MdLineFormat.ordered => '$number. ',
            MdLineFormat.task => '- [ ] ',
            MdLineFormat.quote => '> ',
            MdLineFormat.heading => '',
          };
          return '$indent$prefix$body';
        }(),
    ].join('\n');

    final newText = text.replaceRange(first, last, changed);
    final delta = changed.length - (last - first);
    // Keep the cursor at the end of its line content.
    return TextEditingValue(
      text: newText,
      selection: sel.isCollapsed
          ? TextSelection.collapsed(
              offset: (sel.end + delta).clamp(first, first + changed.length),
            )
          : TextSelection(
              baseOffset: first,
              extentOffset: first + changed.length,
            ),
    );
  }

  static bool _has(String line, MdLineFormat format) {
    final current = _prefix.firstMatch(line)![2] ?? '';
    return switch (format) {
      MdLineFormat.heading => current.startsWith('#'),
      MdLineFormat.task => RegExp(r'^[-*+]\s+\[').hasMatch(current),
      MdLineFormat.bullet =>
        RegExp(r'^[-*+]\s+$').hasMatch(current) ||
            (RegExp(r'^[-*+]\s+').hasMatch(current) && !current.contains('[')),
      MdLineFormat.ordered => RegExp(r'^\d').hasMatch(current),
      MdLineFormat.quote => current.startsWith('>'),
    };
  }

  /// `[selection](https://)` with the address selected for typing; without
  /// a selection [placeholder] is the link text.
  static TextEditingValue insertLink(
    TextEditingValue value,
    String placeholder,
  ) {
    final sel = _selection(value);
    final label = sel.isCollapsed
        ? placeholder
        : value.text.substring(sel.start, sel.end);
    const url = 'https://';
    final inserted = '[$label]($url)';
    final urlStart = sel.start + label.length + 3;
    return TextEditingValue(
      text: value.text.replaceRange(sel.start, sel.end, inserted),
      selection: TextSelection(
        baseOffset: urlStart,
        extentOffset: urlStart + url.length,
      ),
    );
  }

  /// A divider line below the cursor's line.
  static TextEditingValue insertRule(TextEditingValue value) =>
      insertLine(value, '---');

  /// [line] on its own line below the cursor's line; the cursor goes to the
  /// line after it.
  static TextEditingValue insertLine(TextEditingValue value, String line) {
    final sel = _selection(value);
    var end = value.text.indexOf('\n', sel.end);
    if (end < 0) end = value.text.length;
    final inserted = '\n$line\n';
    return TextEditingValue(
      text: value.text.replaceRange(end, end, inserted),
      selection: TextSelection.collapsed(offset: end + inserted.length),
    );
  }

  /// After Enter on a list line: the next line starts with the same marker
  /// (next number, empty to-do box). Enter on an empty item ends the list.
  /// `null` when [next] is not such an Enter.
  static TextEditingValue? continueList(
    TextEditingValue previous,
    TextEditingValue next,
  ) {
    final cursor = next.selection.baseOffset;
    if (!next.selection.isCollapsed ||
        cursor < 1 ||
        next.text.length != previous.text.length + 1 ||
        next.text[cursor - 1] != '\n' ||
        next.text.replaceRange(cursor - 1, cursor, '') != previous.text) {
      return null;
    }
    final lineStart = _lineStart(next.text, cursor - 1);
    final line = next.text.substring(lineStart, cursor - 1);
    final match = RegExp(
      r'^(\s*)([-*+]\s+\[[ xX]\]\s+|[-*+]\s+|(\d{1,9})([.)])\s+|>\s?)',
    ).firstMatch(line);
    if (match == null) return null;
    if (line.substring(match.end).trim().isEmpty) {
      // Empty item: drop its marker and the new line.
      final text = next.text.replaceRange(lineStart, cursor, '');
      return TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: lineStart),
      );
    }
    final marker = match[2]!;
    final indent = match[1]!;
    final String prefix;
    if (match[3] != null) {
      prefix = '$indent${int.parse(match[3]!) + 1}${match[4]} ';
    } else if (marker.contains('[')) {
      prefix = '$indent${marker[0]} [ ] ';
    } else {
      prefix = '$indent$marker';
    }
    return TextEditingValue(
      text: next.text.replaceRange(cursor, cursor, prefix),
      selection: TextSelection.collapsed(offset: cursor + prefix.length),
    );
  }

  /// Start of the line containing [offset].
  static int _lineStart(String text, int offset) =>
      offset <= 0 ? 0 : text.lastIndexOf('\n', offset - 1) + 1;

  static TextSelection _selection(TextEditingValue value) {
    final s = value.selection;
    if (!s.isValid) return TextSelection.collapsed(offset: value.text.length);
    return TextSelection(baseOffset: s.start, extentOffset: s.end);
  }
}

/// Continues lists on Enter while typing.
class ListContinuationFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => MarkdownEditing.continueList(oldValue, newValue) ?? newValue;
}
