import 'package:dijital_dunyam/features/notes/domain/note_markdown.dart';
import 'package:dijital_dunyam/features/notes/presentation/markdown_editing.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('blocks', () {
    test('headings, lists, to-dos, quotes, code and dividers', () {
      final blocks = NoteMarkdown.parse(
        [
          '# Plan',
          'İlk satır',
          'ikinci satır',
          '',
          '- süt',
          '  - yarım yağlı',
          '1. sabah',
          '2) akşam',
          '- [ ] ekmek',
          '- [x] çay',
          '> alıntı',
          '> devamı',
          '```',
          'kod  satırı',
          '```',
          '---',
          '#### Derin',
        ].join('\n'),
      );
      expect(blocks.map((b) => b.runtimeType), [
        MdHeading,
        MdParagraph,
        MdListItem,
        MdListItem,
        MdListItem,
        MdListItem,
        MdListItem,
        MdListItem,
        MdQuote,
        MdCode,
        MdRule,
        MdHeading,
      ]);
      expect((blocks[0] as MdHeading).level, 1);
      expect((blocks[1] as MdParagraph).text, 'İlk satır\nikinci satır');
      final nested = blocks[3] as MdListItem;
      expect(
        (nested.kind, nested.indent, nested.text),
        (MdListKind.bullet, 1, 'yarım yağlı'),
      );
      expect((blocks[5] as MdListItem).number, 2);
      final todo = blocks[6] as MdListItem;
      expect((todo.kind, todo.checked, todo.line), (MdListKind.task, false, 8));
      expect((blocks[7] as MdListItem).checked, isTrue);
      expect((blocks[8] as MdQuote).text, 'alıntı\ndevamı');
      expect((blocks[9] as MdCode).text, 'kod  satırı');
      expect((blocks[11] as MdHeading).level, 3);
    });

    test('plain text and unclosed code fences', () {
      expect(NoteMarkdown.parse('').isEmpty, isTrue);
      final blocks = NoteMarkdown.parse('```\nyarım kalan');
      expect((blocks.single as MdCode).text, 'yarım kalan');
      // "#etiket" without a space is not a heading.
      expect(NoteMarkdown.parse('#etiket').single, isA<MdParagraph>());
    });
  });

  group('inline', () {
    List<MdRun> runs(String s) => NoteMarkdown.parseInline(s);

    test('bold, italic, strikethrough and code', () {
      expect(runs('a **kalın** _eğik_ ~~çizik~~ `kod`'), [
        const MdRun('a '),
        const MdRun('kalın', bold: true),
        const MdRun(' '),
        const MdRun('eğik', italic: true),
        const MdRun(' '),
        const MdRun('çizik', strike: true),
        const MdRun(' '),
        const MdRun('kod', code: true),
      ]);
      expect(runs('***ikisi***'), [
        const MdRun('ikisi', bold: true, italic: true),
      ]);
    });

    test('links: Markdown links and bare web addresses', () {
      expect(runs('[site](https://ornek.com) ve https://a.co/b.'), [
        MdRun('site', link: Uri.parse('https://ornek.com')),
        const MdRun(' ve '),
        MdRun('https://a.co/b', link: Uri.parse('https://a.co/b')),
        const MdRun('.'),
      ]);
      // Only web and mail links become links.
      expect(runs('[x](javascript:alert(1))').single.link, isNull);
    });

    test('unclosed markers, snake_case and escapes stay as typed', () {
      expect(NoteMarkdown.inlinePlain('2 * 3 = 6'), '2 * 3 = 6');
      expect(NoteMarkdown.inlinePlain('**yarım'), '**yarım');
      expect(runs('dosya_adi_v2').single, const MdRun('dosya_adi_v2'));
      expect(runs(r'\*yıldız\*').single, const MdRun('*yıldız*'));
    });
  });

  test('ticking a to-do box changes only its line', () {
    const text = 'Liste\n- [ ] süt\n  * [x] ekmek';
    expect(NoteMarkdown.toggleTask(text, 1), 'Liste\n- [x] süt\n  * [x] ekmek');
    expect(NoteMarkdown.toggleTask(text, 2), 'Liste\n- [ ] süt\n  * [ ] ekmek');
    expect(NoteMarkdown.toggleTask(text, 0), text);
    expect(NoteMarkdown.toggleTask(text, 9), text);
  });

  test('plain text for previews and search', () {
    expect(
      NoteMarkdown.plain(
        '# **Alışveriş**\n- [x] süt\n- ekmek\n3. çay\n---\n> [not](https://a.co)',
      ),
      'Alışveriş\n☑ süt\n• ekmek\n3. çay\nnot',
    );
  });

  group('editing', () {
    TextEditingValue v(String text, int start, [int? end]) => TextEditingValue(
      text: text,
      selection: TextSelection(baseOffset: start, extentOffset: end ?? start),
    );

    test('wrapping a selection and unwrapping it again', () {
      final bold = MarkdownEditing.toggleWrap(v('bir kelime', 4, 10), '**');
      expect(bold.text, 'bir **kelime**');
      expect(
        bold.selection,
        const TextSelection(baseOffset: 6, extentOffset: 12),
      );
      final back = MarkdownEditing.toggleWrap(bold, '**');
      expect(back.text, 'bir kelime');
      expect(
        back.selection,
        const TextSelection(baseOffset: 4, extentOffset: 10),
      );
      final empty = MarkdownEditing.toggleWrap(v('ab', 1), '_');
      expect(empty.text, 'a__b');
      expect(empty.selection, const TextSelection.collapsed(offset: 2));
    });

    test('line formats apply to every selected line and toggle off', () {
      final list = MarkdownEditing.toggleLines(
        v('süt\nekmek', 0, 9),
        MdLineFormat.ordered,
      );
      expect(list.text, '1. süt\n2. ekmek');
      expect(
        MarkdownEditing.toggleLines(list, MdLineFormat.ordered).text,
        'süt\nekmek',
      );
      // Another list format replaces the marker.
      expect(
        MarkdownEditing.toggleLines(list, MdLineFormat.task).text,
        '- [ ] süt\n- [ ] ekmek',
      );
      // Headings cycle through three sizes and back.
      var h = v('Başlık', 3);
      final levels = <String>[];
      for (var i = 0; i < 4; i++) {
        h = MarkdownEditing.toggleLines(h, MdLineFormat.heading);
        levels.add(h.text);
      }
      expect(levels, ['# Başlık', '## Başlık', '### Başlık', 'Başlık']);
    });

    test('links select the address for typing', () {
      final link = MarkdownEditing.insertLink(v('site', 0, 4), 'metin');
      expect(link.text, '[site](https://)');
      expect(
        link.text.substring(link.selection.start, link.selection.end),
        'https://',
      );
      expect(
        MarkdownEditing.insertLink(v('', 0), 'metin').text,
        '[metin](https://)',
      );
      expect(MarkdownEditing.insertRule(v('a\nb', 0)).text, 'a\n---\n\nb');
    });

    test('Enter continues lists and ends them on an empty item', () {
      TextEditingValue? enter(String before) => MarkdownEditing.continueList(
        v(before, before.length),
        v('$before\n', before.length + 1),
      );
      expect(enter('- süt')?.text, '- süt\n- ');
      expect(enter('  3. çay')?.text, '  3. çay\n  4. ');
      expect(enter('- [x] ekmek')?.text, '- [x] ekmek\n- [ ] ');
      expect(enter('düz metin'), isNull);
      final end = enter('a\n- ');
      expect(end?.text, 'a\n');
      expect(end?.selection, const TextSelection.collapsed(offset: 2));
    });
  });
}
