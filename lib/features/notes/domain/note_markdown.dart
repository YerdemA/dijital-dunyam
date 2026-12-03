import 'package:dijital_dunyam/core/utils/image_refs.dart';
import 'package:flutter/foundation.dart';

/// The small Markdown dialect of notes: headings, bold/italic/strikethrough,
/// inline code, links, bullet/numbered lists, to-do boxes, quotes, code
/// blocks, dividers and pictures (`![](image:<file>)` on their own line).
/// Line based so a to-do box maps to its source line.
///
/// Unlike strict Markdown, single line breaks are kept: notes are typed on
/// phones, where a new line means a new line.
abstract final class NoteMarkdown {
  static final RegExp _heading = RegExp(r'^(#{1,6})\s+(.*)$');
  static final RegExp _rule = RegExp(r'^\s*([-*_])(\s*\1){2,}\s*$');
  static final RegExp _task = RegExp(r'^(\s*)[-*+]\s+\[([ xX])\](?:\s+(.*))?$');
  static final RegExp _bullet = RegExp(r'^(\s*)[-*+]\s+(.*)$');
  static final RegExp _ordered = RegExp(r'^(\s*)(\d{1,9})[.)]\s+(.*)$');
  static final RegExp _quote = RegExp(r'^\s*>\s?(.*)$');
  static final RegExp _fence = RegExp(r'^\s*```');

  /// Deepest list indent shown.
  static const int maxIndent = 4;

  static List<MdBlock> parse(String text) {
    final lines = text.split('\n');
    final blocks = <MdBlock>[];
    final paragraph = <String>[];
    final quote = <String>[];

    void flush() {
      if (paragraph.isNotEmpty) {
        blocks.add(MdParagraph(paragraph.join('\n')));
        paragraph.clear();
      }
      if (quote.isNotEmpty) {
        blocks.add(MdQuote(quote.join('\n')));
        quote.clear();
      }
    }

    for (var i = 0; i < lines.length; i++) {
      final line = lines[i];
      if (_fence.hasMatch(line)) {
        flush();
        final code = <String>[];
        var j = i + 1;
        while (j < lines.length && !_fence.hasMatch(lines[j])) {
          code.add(lines[j]);
          j++;
        }
        blocks.add(MdCode(code.join('\n')));
        i = j; // Skips the closing fence (or runs off the end).
        continue;
      }
      if (line.trim().isEmpty) {
        flush();
        continue;
      }
      final quoted = _quote.firstMatch(line);
      if (quoted != null) {
        if (paragraph.isNotEmpty) flush();
        quote.add(quoted[1]!);
        continue;
      }
      if (quote.isNotEmpty) flush();
      final image = ImageRefs.pattern.firstMatch(line);
      if (image != null && line.trim() == image[0]) {
        flush();
        blocks.add(MdImage(image[1]!));
        continue;
      }
      final heading = _heading.firstMatch(line);
      if (heading != null) {
        flush();
        blocks.add(MdHeading(heading[1]!.length.clamp(1, 3), heading[2]!));
        continue;
      }
      if (_rule.hasMatch(line)) {
        flush();
        blocks.add(const MdRule());
        continue;
      }
      final task = _task.firstMatch(line);
      if (task != null) {
        flush();
        blocks.add(
          MdListItem(
            kind: MdListKind.task,
            indent: _indent(task[1]!),
            text: task[3] ?? '',
            checked: task[2] != ' ',
            line: i,
          ),
        );
        continue;
      }
      final bullet = _bullet.firstMatch(line);
      if (bullet != null) {
        flush();
        blocks.add(
          MdListItem(
            kind: MdListKind.bullet,
            indent: _indent(bullet[1]!),
            text: bullet[2]!,
            line: i,
          ),
        );
        continue;
      }
      final ordered = _ordered.firstMatch(line);
      if (ordered != null) {
        flush();
        blocks.add(
          MdListItem(
            kind: MdListKind.ordered,
            indent: _indent(ordered[1]!),
            text: ordered[3]!,
            number: int.parse(ordered[2]!),
            line: i,
          ),
        );
        continue;
      }
      paragraph.add(line);
    }
    flush();
    return blocks;
  }

  static int _indent(String spaces) {
    final width = spaces.replaceAll('\t', '  ').length;
    return (width ~/ 2).clamp(0, maxIndent);
  }

  /// [text] with the to-do box on [line] ticked or unticked; unchanged when
  /// that line is not a to-do.
  static String toggleTask(String text, int line) {
    final lines = text.split('\n');
    if (line < 0 || line >= lines.length) return text;
    final match = RegExp(r'^(\s*[-*+]\s+\[)([ xX])(\])')
        .firstMatch(lines[line]);
    if (match == null) return text;
    final mark = match[2] == ' ' ? 'x' : ' ';
    lines[line] =
        '${match[1]}$mark${match[3]}${lines[line].substring(match.end)}';
    return lines.join('\n');
  }

  /// Readable text without the markers, one line per block: list previews,
  /// search and conversions.
  static String plain(String text) => [
    for (final block in parse(text))
      switch (block) {
        MdHeading(:final text) => inlinePlain(text),
        MdParagraph(:final text) => inlinePlain(text),
        MdQuote(:final text) => inlinePlain(text),
        MdCode(:final text) => text,
        MdRule() || MdImage() => '',
        MdListItem(:final kind, :final text, :final checked, :final number) =>
          switch (kind) {
            MdListKind.bullet => '• ${inlinePlain(text)}',
            MdListKind.ordered => '$number. ${inlinePlain(text)}',
            MdListKind.task => '${checked ? '☑' : '☐'} ${inlinePlain(text)}',
          },
      },
  ].where((l) => l.trim().isNotEmpty).join('\n');

  static String inlinePlain(String text) =>
      parseInline(text).map((r) => r.text).join();

  /// Bold, italic, strikethrough, code and links of one block. Unclosed
  /// markers stay as typed.
  static List<MdRun> parseInline(String text) {
    final runs = <MdRun>[];
    _inline(text, const MdRun(''), runs);
    // Merge neighbours with the same style.
    final merged = <MdRun>[];
    for (final run in runs) {
      if (run.text.isEmpty) continue;
      if (merged.isNotEmpty && merged.last.sameStyle(run)) {
        merged.last = merged.last.withText(merged.last.text + run.text);
      } else {
        merged.add(run);
      }
    }
    return merged;
  }

  static final RegExp _link = RegExp(r'^\[([^\]\n]+)\]\(([^)\s]+)\)');
  static final RegExp _bareUrl = RegExp(r'^https?://[^\s<>()\[\]]+');
  static final RegExp _wordChar = RegExp(r'[\p{L}\p{N}]', unicode: true);

  static void _inline(String text, MdRun style, List<MdRun> out) {
    final buffer = StringBuffer();
    void literal(String s) => buffer.write(s);
    void emit(MdRun run) {
      if (buffer.isNotEmpty) {
        out.add(style.withText(buffer.toString()));
        buffer.clear();
      }
      out.add(run);
    }

    var i = 0;
    while (i < text.length) {
      final rest = text.substring(i);
      final c = text[i];

      if (c == r'\' &&
          i + 1 < text.length &&
          r'\`*_~[]()#>-'.contains(text[i + 1])) {
        literal(text[i + 1]);
        i += 2;
        continue;
      }
      if (c == '`') {
        final end = text.indexOf('`', i + 1);
        if (end > i + 1) {
          emit(style.copyWith(text: text.substring(i + 1, end), code: true));
          i = end + 1;
          continue;
        }
      }
      if (style.link == null) {
        final link = _link.firstMatch(rest);
        if (link != null) {
          final url = _safeUrl(link[2]!);
          if (url != null) {
            emit(style.withText(''));
            _inline(link[1]!, style.copyWith(text: '', link: url), out);
            i += link.end;
            continue;
          }
        }
        final bare = _bareUrl.firstMatch(rest);
        final before = i == 0 ? '' : text[i - 1];
        if (bare != null && !_wordChar.hasMatch(before)) {
          var url = bare[0]!;
          // A sentence's full stop or comma is not part of the address.
          while (url.isNotEmpty && '.,;:!?'.contains(url[url.length - 1])) {
            url = url.substring(0, url.length - 1);
          }
          final uri = _safeUrl(url);
          if (uri != null) {
            emit(style.copyWith(text: url, link: uri));
            i += url.length;
            continue;
          }
        }
      }
      final delimiter = _delimiterAt(text, i);
      if (delimiter != null) {
        final end = _closing(text, i + delimiter.length, delimiter);
        if (end != null) {
          emit(style.withText(''));
          final inner = text.substring(i + delimiter.length, end);
          final next = switch (delimiter) {
            '**' || '__' => style.copyWith(text: '', bold: true),
            '~~' => style.copyWith(text: '', strike: true),
            _ => style.copyWith(text: '', italic: true),
          };
          _inline(inner, next, out);
          i = end + delimiter.length;
          continue;
        }
      }
      literal(c);
      i++;
    }
    if (buffer.isNotEmpty) out.add(style.withText(buffer.toString()));
  }

  /// `**`, `__`, `~~`, `*` or `_` opening at [i] (followed by text).
  static String? _delimiterAt(String text, int i) {
    for (final d in const ['**', '__', '~~', '*', '_']) {
      if (!text.startsWith(d, i)) continue;
      final after = i + d.length;
      if (after >= text.length || text[after].trim().isEmpty) continue;
      // snake_case words are not italic.
      if (d.startsWith('_') && i > 0 && _wordChar.hasMatch(text[i - 1])) {
        continue;
      }
      return d;
    }
    return null;
  }

  static int? _closing(String text, int from, String d) {
    var j = from;
    while (true) {
      final end = text.indexOf(d, j);
      if (end < 0) return null;
      final valid =
          end > from &&
          text[end - 1].trim().isNotEmpty &&
          // `*a**` : the single-star match must not be half of a double.
          !(d.length == 1 && end + 1 < text.length && text[end + 1] == d) &&
          !(d.startsWith('_') &&
              end + d.length < text.length &&
              _wordChar.hasMatch(text[end + d.length]));
      if (valid) {
        // `***a***`: the double closes on the last two stars.
        var close = end;
        while (d.length == 2 &&
            close + d.length < text.length &&
            text[close + d.length] == d[0]) {
          close++;
        }
        return close;
      }
      j = end + 1;
    }
  }

  /// Only web and mail links open; anything else stays text.
  static Uri? _safeUrl(String raw) {
    final uri = Uri.tryParse(raw);
    if (uri == null) return null;
    return switch (uri.scheme) {
      'http' || 'https' when uri.host.isNotEmpty => uri,
      'mailto' when uri.path.isNotEmpty => uri,
      _ => null,
    };
  }
}

sealed class MdBlock {
  const new();
}

@immutable
class MdHeading extends MdBlock {
  const new(this.level, this.text);

  /// 1–3 (deeper levels are shown as 3).
  final int level;
  final String text;
}

@immutable
class MdParagraph extends MdBlock {
  const new(this.text);
  final String text;
}

@immutable
class MdQuote extends MdBlock {
  const new(this.text);
  final String text;
}

@immutable
class MdCode extends MdBlock {
  const new(this.text);
  final String text;
}

@immutable
class MdRule extends MdBlock {
  const new();
}

/// A picture from the image store.
@immutable
class MdImage extends MdBlock {
  const new(this.fileName);
  final String fileName;
}

enum MdListKind { bullet, ordered, task }

@immutable
class MdListItem extends MdBlock {
  const new({
    required this.kind,
    required this.indent,
    required this.text,
    required this.line,
    this.checked = false,
    this.number = 1,
  });

  final MdListKind kind;
  final int indent;
  final String text;

  /// Source line (0-based), for ticking a to-do box.
  final int line;
  final bool checked;
  final int number;
}

/// A piece of text with one style.
@immutable
class MdRun {
  const new(
    this.text, {
    this.bold = false,
    this.italic = false,
    this.strike = false,
    this.code = false,
    this.link,
  });

  final String text;
  final bool bold;
  final bool italic;
  final bool strike;
  final bool code;
  final Uri? link;

  MdRun withText(String value) => copyWith(text: value);

  MdRun copyWith({
    required String text,
    bool? bold,
    bool? italic,
    bool? strike,
    bool? code,
    Uri? link,
  }) => MdRun(
    text,
    bold: bold ?? this.bold,
    italic: italic ?? this.italic,
    strike: strike ?? this.strike,
    code: code ?? this.code,
    link: link ?? this.link,
  );

  bool sameStyle(MdRun o) =>
      o.bold == bold &&
      o.italic == italic &&
      o.strike == strike &&
      o.code == code &&
      o.link == link;

  @override
  bool operator ==(Object other) =>
      other is MdRun && other.text == text && sameStyle(other);

  @override
  int get hashCode => Object.hash(text, bold, italic, strike, code, link);

  @override
  String toString() {
    final flags = [
      text,
      if (bold) 'b',
      if (italic) 'i',
      if (strike) 's',
      if (code) 'c',
      ?link,
    ];
    return 'MdRun(${flags.join(', ')})';
  }
}
