import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/notes/domain/note_markdown.dart';
import 'package:dijital_dunyam/features/notes/presentation/note_colors.dart';
import 'package:material_ui/material_ui.dart';

/// Note preview in the notes grid. [onMenu] opens the note's actions: with
/// the pointer position for a right click, `null` for a long press.
class NoteCard extends StatelessWidget {
  const new({
    required this.note,
    required this.tagNames,
    required this.onTap,
    required this.onMenu,
    super.key,
  });

  final Note note;

  /// Tag id → name (live tags only).
  final Map<String, String> tagNames;
  final VoidCallback onTap;
  final void Function(Offset? globalPosition) onMenu;

  static const int _titleLines = 2;
  static const int _bodyLines = 8;
  static const int _checklistPreview = 5;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final text = context.textTheme;
    final muted = context.colorScheme.onSurfaceVariant;
    final tags = [for (final id in note.tagIds) ?tagNames[id]]..sort();
    final items = note.checklist.where((i) => i.text.trim().isNotEmpty);
    final hasTitle = note.title.trim().isNotEmpty;
    final body = NoteMarkdown.plain(note.body).trim();

    return Semantics(
      button: true,
      label: hasTitle ? null : l10n.noteUntitled,
      child: Material(
        color: note.color.background(context),
        shape: RoundedRectangleBorder(
          borderRadius: context.shapes.mdAll,
          side: note.color == null
              ? BorderSide(color: context.colorScheme.outlineVariant)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          onLongPress: () => onMenu(null),
          onSecondaryTapUp: (d) => onMenu(d.globalPosition),
          child: Padding(
            padding: const EdgeInsets.all(AppSpacing.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: AppSpacing.sm,
              children: [
                if (hasTitle)
                  Text(
                    note.title,
                    maxLines: _titleLines,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium,
                  ),
                if (note.kind == NoteKind.text && body.isNotEmpty)
                  Text(
                    body,
                    maxLines: _bodyLines,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium,
                  ),
                if (note.kind == NoteKind.checklist && items.isNotEmpty)
                  _ChecklistPreview(
                    items: items.take(_checklistPreview).toList(),
                    hidden: items.length - _checklistPreview,
                  ),
                if (tags.isNotEmpty)
                  Wrap(
                    spacing: AppSpacing.xs,
                    runSpacing: AppSpacing.xs,
                    children: [
                      for (final tag in tags)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                            vertical: AppSpacing.xs / 2,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: context.shapes.smAll,
                            border: Border.all(
                              color: context.colorScheme.outlineVariant,
                            ),
                          ),
                          child: Text(
                            tag,
                            style: text.labelSmall?.copyWith(color: muted),
                          ),
                        ),
                    ],
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ChecklistPreview extends StatelessWidget {
  const new({required this.items, required this.hidden});

  final List<ChecklistItem> items;
  final int hidden;

  @override
  Widget build(BuildContext context) {
    final text = context.textTheme;
    final muted = context.colorScheme.onSurfaceVariant;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.xs,
      children: [
        for (final item in items)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.sm,
            children: [
              Icon(
                item.done ? Icons.check_box : Icons.check_box_outline_blank,
                size: AppSizes.iconSm,
                color: muted,
              ),
              Expanded(
                child: Text(
                  item.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: text.bodyMedium?.copyWith(
                    color: item.done ? muted : null,
                    decoration: item.done ? TextDecoration.lineThrough : null,
                  ),
                ),
              ),
            ],
          ),
        if (hidden > 0)
          Text(
            context.l10n.noteChecklistMore(hidden),
            style: text.labelMedium?.copyWith(color: muted),
          ),
      ],
    );
  }
}
