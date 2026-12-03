import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/app_typography.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/notes/domain/note_markdown.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// A note's text shown formatted (read mode). To-do boxes tick in place;
/// links open outside the app.
class NoteMarkdownView extends StatefulWidget {
  const new({
    required this.text,
    required this.onToggleTask,
    required this.onOpenLink,
    this.imageOf,
    super.key,
  });

  final String text;

  /// Source line of the tapped to-do box.
  final ValueChanged<int> onToggleTask;
  final ValueChanged<Uri> onOpenLink;

  /// A stored picture, or `null` when it is not on this device (yet).
  final ImageProvider? Function(String fileName)? imageOf;

  static ValueKey<String> taskKey(int line) =>
      ValueKey('noteMarkdown.task.$line');

  @override
  State<NoteMarkdownView> createState() => _NoteMarkdownViewState();
}

class _NoteMarkdownViewState extends State<NoteMarkdownView> {
  final _recognizers = <TapGestureRecognizer>[];

  void _disposeRecognizers() {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
  }

  @override
  void dispose() {
    _disposeRecognizers();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _disposeRecognizers();
    final blocks = NoteMarkdown.parse(widget.text);
    final text = context.textTheme;
    final scheme = context.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, block) in blocks.indexed)
          Padding(
            padding: EdgeInsets.only(
              top: index == 0 ? 0 : _gapBefore(block, blocks[index - 1]),
            ),
            child: switch (block) {
              MdHeading(:final level, text: final t) => _rich(
                t,
                switch (level) {
                  1 => text.headlineSmall,
                  2 => text.titleLarge,
                  _ => text.titleMedium,
                }?.copyWith(fontWeight: FontWeight.w700),
              ),
              MdParagraph(text: final t) => _rich(t, text.bodyLarge),
              MdQuote(text: final t) => _quote(context, t),
              MdCode(text: final t) => _code(context, t),
              MdRule() => Divider(
                height: AppSpacing.lg,
                color: scheme.outlineVariant,
              ),
              MdListItem() => _listItem(context, block),
              MdImage(:final fileName) => _image(context, fileName),
            },
          ),
      ],
    );
  }

  Widget _image(BuildContext context, String fileName) {
    final scheme = context.colorScheme;
    final missing = Container(
      height: AppSizes.minTapTarget * 2,
      color: scheme.surfaceContainerHighest,
      alignment: Alignment.center,
      child: Icon(
        Icons.image_not_supported_outlined,
        color: scheme.onSurfaceVariant,
        semanticLabel: context.l10n.noteImageMissing,
      ),
    );
    final image = widget.imageOf?.call(fileName);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxHeight: AppSizes.noteImageMaxHeight,
        ),
        child: ClipRRect(
          borderRadius: context.shapes.mdAll,
          child: image == null
              ? missing
              : Image(
                  image: image,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  semanticLabel: context.l10n.noteImage,
                  errorBuilder: (_, _, _) => missing,
                ),
        ),
      ),
    );
  }

  double _gapBefore(MdBlock block, MdBlock previous) {
    if (block is MdHeading) return AppSpacing.lg;
    if (block is MdListItem && previous is MdListItem) return AppSpacing.xs;
    return AppSpacing.md;
  }

  Widget _rich(String source, TextStyle? style) =>
      Text.rich(TextSpan(style: style, children: _spans(source, style)));

  List<InlineSpan> _spans(String source, TextStyle? base) {
    final scheme = context.colorScheme;
    return [
      for (final run in NoteMarkdown.parseInline(source))
        TextSpan(
          text: run.text,
          style: TextStyle(
            fontWeight: run.bold ? FontWeight.w700 : null,
            fontStyle: run.italic ? FontStyle.italic : null,
            decoration: TextDecoration.combine([
              if (run.strike) TextDecoration.lineThrough,
              if (run.link != null) TextDecoration.underline,
            ]),
            color: run.link != null ? scheme.primary : null,
            fontFamily: run.code ? AppTypography.mono : null,
            fontFamilyFallback: run.code ? AppTypography.monoFallback : null,
            backgroundColor: run.code ? scheme.surfaceContainerHighest : null,
          ),
          recognizer: run.link == null ? null : _tap(run.link!),
          mouseCursor: run.link == null ? null : SystemMouseCursors.click,
        ),
    ];
  }

  TapGestureRecognizer _tap(Uri link) {
    final recognizer = TapGestureRecognizer()
      ..onTap = () => widget.onOpenLink(link);
    _recognizers.add(recognizer);
    return recognizer;
  }

  Widget _quote(BuildContext context, String source) {
    final scheme = context.colorScheme;
    return Container(
      padding: const EdgeInsetsDirectional.only(
        start: AppSpacing.md,
        top: AppSpacing.xs,
        bottom: AppSpacing.xs,
      ),
      decoration: BoxDecoration(
        border: BorderDirectional(
          start: BorderSide(
            color: scheme.primary,
            width: AppSizes.eventColorBar,
          ),
        ),
      ),
      child: _rich(
        source,
        context.textTheme.bodyLarge?.copyWith(
          color: scheme.onSurfaceVariant,
          fontStyle: FontStyle.italic,
        ),
      ),
    );
  }

  Widget _code(BuildContext context, String source) {
    final scheme = context.colorScheme;
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: context.shapes.smAll,
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Text(
          source,
          style: context.textTheme.bodyMedium?.copyWith(
            fontFamily: AppTypography.mono,
            fontFamilyFallback: AppTypography.monoFallback,
          ),
        ),
      ),
    );
  }

  Widget _listItem(BuildContext context, MdListItem item) {
    final text = context.textTheme;
    final scheme = context.colorScheme;
    final l10n = context.l10n;
    final style = text.bodyLarge?.copyWith(
      color: item.checked ? scheme.onSurfaceVariant : null,
      decoration: item.checked ? TextDecoration.lineThrough : null,
    );
    final marker = switch (item.kind) {
      // Full 48 dp tap target (Material default).
      MdListKind.task => Checkbox(
        key: NoteMarkdownView.taskKey(item.line),
        value: item.checked,
        semanticLabel: item.checked
            ? l10n.noteMarkdownUntick(NoteMarkdown.inlinePlain(item.text))
            : l10n.noteMarkdownTick(NoteMarkdown.inlinePlain(item.text)),
        onChanged: (_) => widget.onToggleTask(item.line),
      ),
      MdListKind.bullet => SizedBox(
        width: AppSizes.iconMd,
        child: Text(
          item.indent.isEven ? '•' : '◦',
          textAlign: TextAlign.center,
          style: text.bodyLarge?.copyWith(color: scheme.primary),
        ),
      ),
      MdListKind.ordered => ConstrainedBox(
        constraints: const BoxConstraints(minWidth: AppSizes.iconMd),
        child: Text(
          '${item.number}.',
          style: text.bodyLarge?.copyWith(
            color: scheme.primary,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    };
    return Padding(
      padding: EdgeInsetsDirectional.only(start: AppSpacing.xl * item.indent),
      child: Row(
        crossAxisAlignment: item.kind == MdListKind.task
            ? CrossAxisAlignment.center
            : CrossAxisAlignment.start,
        children: [
          marker,
          const SizedBox(width: AppSpacing.sm),
          Expanded(child: _rich(item.text, style)),
        ],
      ),
    );
  }
}
