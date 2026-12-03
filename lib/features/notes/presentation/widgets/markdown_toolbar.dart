import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/notes/presentation/markdown_editing.dart';
import 'package:material_ui/material_ui.dart';

/// One toolbar action: a text edit on the body.
typedef MarkdownEdit = TextEditingValue Function(TextEditingValue value);

/// Formatting buttons under the note text (edit mode). Users never need to
/// know the Markdown signs: each button writes them.
class MarkdownToolbar extends StatelessWidget {
  const new({required this.onEdit, this.onImage, super.key});

  /// Applies an edit to the body (keeps focus and selection).
  final ValueChanged<MarkdownEdit> onEdit;

  /// Picks a picture to add below the cursor's line; no button when `null`.
  final VoidCallback? onImage;

  static ValueKey<String> buttonKey(String name) =>
      ValueKey('markdownToolbar.$name');

  /// Edits shared with the keyboard shortcuts.
  static TextEditingValue bold(TextEditingValue v) =>
      MarkdownEditing.toggleWrap(v, '**');
  static TextEditingValue italic(TextEditingValue v) =>
      MarkdownEditing.toggleWrap(v, '_');

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final buttons = <(String, IconData, String, MarkdownEdit)>[
      (
        'heading',
        Icons.title,
        l10n.markdownHeading,
        (v) => MarkdownEditing.toggleLines(v, MdLineFormat.heading),
      ),
      ('bold', Icons.format_bold, l10n.markdownBold, bold),
      ('italic', Icons.format_italic, l10n.markdownItalic, italic),
      (
        'strike',
        Icons.format_strikethrough,
        l10n.markdownStrike,
        (v) => MarkdownEditing.toggleWrap(v, '~~'),
      ),
      (
        'task',
        Icons.check_box_outlined,
        l10n.markdownTask,
        (v) => MarkdownEditing.toggleLines(v, MdLineFormat.task),
      ),
      (
        'bullet',
        Icons.format_list_bulleted,
        l10n.markdownBullet,
        (v) => MarkdownEditing.toggleLines(v, MdLineFormat.bullet),
      ),
      (
        'ordered',
        Icons.format_list_numbered,
        l10n.markdownOrdered,
        (v) => MarkdownEditing.toggleLines(v, MdLineFormat.ordered),
      ),
      (
        'quote',
        Icons.format_quote,
        l10n.markdownQuote,
        (v) => MarkdownEditing.toggleLines(v, MdLineFormat.quote),
      ),
      (
        'link',
        Icons.link,
        l10n.markdownLink,
        (v) => MarkdownEditing.insertLink(v, l10n.markdownLinkPlaceholder),
      ),
      (
        'code',
        Icons.code,
        l10n.markdownCode,
        (v) => MarkdownEditing.toggleWrap(v, '`'),
      ),
      (
        'rule',
        Icons.horizontal_rule,
        l10n.markdownRule,
        MarkdownEditing.insertRule,
      ),
    ];
    return Material(
      color: context.colorScheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Semantics(
          container: true,
          label: l10n.markdownToolbar,
          child: Scrollbar(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              // Taps keep the keyboard and the selection in the text.
              child: ExcludeFocus(
                child: Row(
                  children: [
                    if (onImage case final pick?)
                      IconButton(
                        key: buttonKey('image'),
                        tooltip: l10n.markdownImage,
                        icon: const Icon(Icons.image_outlined),
                        onPressed: pick,
                      ),
                    for (final (name, icon, tooltip, edit) in buttons)
                      IconButton(
                        key: buttonKey(name),
                        tooltip: tooltip,
                        icon: Icon(icon),
                        onPressed: () => onEdit(edit),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
