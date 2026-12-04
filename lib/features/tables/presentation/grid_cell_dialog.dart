import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/color_swatch_button.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_labels.dart';
import 'package:dijital_dunyam/features/tables/presentation/widgets/grid_table.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

/// Keys of the cell dialog.
abstract final class GridCellDialogKeys {
  static const ValueKey<String> field = ValueKey('gridCell.field');
  static const ValueKey<String> save = ValueKey('gridCell.save');
  static const ValueKey<String> clear = ValueKey('gridCell.clear');
  static const ValueKey<String> checkbox = ValueKey('gridCell.checkbox');
  static const ValueKey<String> done = ValueKey('gridCell.done');
  static const ValueKey<String> date = ValueKey('gridCell.date');
  static const ValueKey<String> clearDate = ValueKey('gridCell.clearDate');
  static const ValueKey<String> note = ValueKey('gridCell.note');
  static const ValueKey<String> newTag = ValueKey('gridCell.newTag');
  static const ValueKey<String> merge = ValueKey('gridCell.merge');
  static ValueKey<String> color(GridCellColor? color) =>
      ValueKey('gridCell.color.${color?.name ?? 'none'}');
  static ValueKey<String> emoji(String? emoji) =>
      ValueKey('gridCell.emoji.${emoji ?? 'none'}');
  static ValueKey<String> tag(String? id) =>
      ValueKey('gridCell.tag.${id ?? 'none'}');
}

/// Emojis offered in the cell editor (data, not text to translate).
const List<String> gridEmojis = [
  '✅', '⭐', '❗', '❤️', '🔥', '📚', '📐', '🧪', '🎨', '🎵', //
  '🏃', '💪', '⚽', '🧘', '💧', '🍎', '🥗', '😴', '🧹', '🧺', //
  '🛒', '💊', '🎂', '✈️', //
];

/// Picks a calendar date (floating: UTC midnight) starting at [initial].
Future<DateTime?> pickGridDate(BuildContext context, DateTime? initial) async {
  final now = clock.now();
  final start = initial ?? DateTime.utc(now.year, now.month, now.day);
  final picked = await showDatePicker(
    context: context,
    initialDate: DateTime(start.year, start.month, start.day),
    firstDate: DateTime(start.year - 100),
    lastDate: DateTime(start.year + 100),
  );
  return picked == null
      ? null
      : DateTime.utc(picked.year, picked.month, picked.day);
}

/// Edits all of a cell: text, tick box, emoji, tag, date, note and color.
/// Returns the new content, or `null` when cancelled; "Temizle" returns an
/// empty cell. [onNewTag] makes a tag of the table (the new tag, or `null`).
Future<GridCell?> showGridCellDialog(
  BuildContext context, {
  required String title,
  required GridCell cell,
  required List<GridTag> tags,
  required Future<GridTag?> Function() onNewTag,
  String? mergeLabel,
  Future<String?> Function()? onMerge,
}) => showDialog(
  context: context,
  builder: (_) => _GridCellDialog(
    title: title,
    cell: cell,
    tags: tags,
    onNewTag: onNewTag,
    mergeLabel: mergeLabel,
    onMerge: onMerge,
  ),
);

class _GridCellDialog extends StatefulWidget {
  const new({
    required this.title,
    required this.cell,
    required this.tags,
    required this.onNewTag,
    this.mergeLabel,
    this.onMerge,
  });

  final String title;
  final GridCell cell;
  final List<GridTag> tags;
  final Future<GridTag?> Function() onNewTag;

  /// Current block size ("1 satır × 1 sütun").
  final String? mergeLabel;

  /// Opens the merge dialog; returns the new [mergeLabel] (or `null`).
  final Future<String?> Function()? onMerge;

  @override
  State<_GridCellDialog> createState() => _GridCellDialogState();
}

class _GridCellDialogState extends State<_GridCellDialog> {
  late final _controller = TextEditingController(text: widget.cell.text)
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: widget.cell.text.length,
    );
  late final _note = TextEditingController(text: widget.cell.note ?? '');
  late GridCell _cell = widget.cell;
  late final List<GridTag> _tags = [...widget.tags];
  late String? _mergeLabel = widget.mergeLabel;

  @override
  void dispose() {
    _controller.dispose();
    _note.dispose();
    super.dispose();
  }

  void _save() {
    final note = _note.text.trim();
    Navigator.of(context).pop(
      _cell.copyWith(
        text: _controller.text.trim(),
        note: note.isEmpty ? null : note,
      ),
    );
  }

  Future<void> _newTag() async {
    final tag = await widget.onNewTag();
    if (tag == null || !mounted) return;
    setState(() {
      _tags.add(tag);
      _cell = _cell.copyWith(tagId: tag.id);
    });
  }

  Future<void> _pickDate() async {
    final date = await pickGridDate(context, _cell.date);
    if (date != null && mounted) {
      setState(() => _cell = _cell.copyWith(date: date));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final label = context.textTheme.labelLarge;
    final date = _cell.date;
    final checked = _cell.checked;
    Widget section(String text) => Padding(
      padding: const EdgeInsets.only(top: AppSpacing.md, bottom: AppSpacing.xs),
      child: Text(text, style: label),
    );

    return AlertDialog(
      title: Text(widget.title, maxLines: 2, overflow: TextOverflow.ellipsis),
      scrollable: true,
      content: SizedBox(
        width: AppSizes.readableMaxWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: GridCellDialogKeys.field,
              controller: _controller,
              autofocus: true,
              minLines: 1,
              maxLines: 4,
              maxLength: GridLimits.maxCellText,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(hintText: l10n.gridCellHint),
              onSubmitted: (_) => _save(),
            ),
            section(l10n.gridCellColor),
            Wrap(
              children: [
                for (final c in <GridCellColor?>[null, ...GridCellColor.values])
                  ColorSwatchButton(
                    key: GridCellDialogKeys.color(c),
                    color: c.swatch(context),
                    label: c.label(l10n),
                    selected: c == _cell.color,
                    onTap: () =>
                        setState(() => _cell = _cell.copyWith(color: c)),
                  ),
              ],
            ),
            SwitchListTile(
              key: GridCellDialogKeys.checkbox,
              contentPadding: EdgeInsets.zero,
              title: Text(l10n.gridCellCheckbox),
              value: checked != null,
              onChanged: (on) => setState(
                () => _cell = _cell.copyWith(checked: on ? false : null),
              ),
            ),
            if (checked != null)
              CheckboxListTile(
                key: GridCellDialogKeys.done,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: Text(l10n.gridCellDone),
                value: checked,
                onChanged: (v) =>
                    setState(() => _cell = _cell.copyWith(checked: v ?? false)),
              ),
            section(l10n.gridCellTag),
            Wrap(
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                ChoiceChip(
                  key: GridCellDialogKeys.tag(null),
                  label: Text(l10n.gridCellNoTag),
                  selected: _cell.tagId == null,
                  onSelected: (_) =>
                      setState(() => _cell = _cell.copyWith(tagId: null)),
                ),
                for (final t in _tags)
                  ChoiceChip(
                    key: GridCellDialogKeys.tag(t.id),
                    label: Text(t.label),
                    avatar: CircleAvatar(
                      backgroundColor: (t.color as GridCellColor?).swatch(
                        context,
                      ),
                    ),
                    selected: _cell.tagId == t.id,
                    onSelected: (_) =>
                        setState(() => _cell = _cell.copyWith(tagId: t.id)),
                  ),
                ActionChip(
                  key: GridCellDialogKeys.newTag,
                  avatar: const Icon(Icons.add),
                  label: Text(l10n.gridTagNew),
                  onPressed: _newTag,
                ),
              ],
            ),
            section(l10n.gridCellEmoji),
            Wrap(
              children: [
                IconButton(
                  key: GridCellDialogKeys.emoji(null),
                  tooltip: l10n.gridCellNoEmoji,
                  isSelected: _cell.emoji == null,
                  icon: const Icon(Icons.block),
                  onPressed: () =>
                      setState(() => _cell = _cell.copyWith(emoji: null)),
                ),
                for (final e in {...gridEmojis, ?_cell.emoji})
                  IconButton(
                    key: GridCellDialogKeys.emoji(e),
                    isSelected: _cell.emoji == e,
                    style: IconButton.styleFrom(
                      backgroundColor: _cell.emoji == e
                          ? context.colorScheme.secondaryContainer
                          : null,
                    ),
                    icon: Text(e, style: context.textTheme.titleMedium),
                    onPressed: () =>
                        setState(() => _cell = _cell.copyWith(emoji: e)),
                  ),
              ],
            ),
            section(l10n.gridCellDate),
            ListTile(
              key: GridCellDialogKeys.date,
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.event_outlined),
              title: Text(
                date == null
                    ? l10n.gridCellAddDate
                    : DateFormat.yMMMMd(l10n.localeName)
                          .format(DateTime(date.year, date.month, date.day)),
              ),
              onTap: _pickDate,
              trailing: date == null
                  ? null
                  : IconButton(
                      key: GridCellDialogKeys.clearDate,
                      tooltip: l10n.gridCellRemoveDate,
                      icon: const Icon(Icons.close),
                      onPressed: () =>
                          setState(() => _cell = _cell.copyWith(date: null)),
                    ),
            ),
            if (widget.onMerge case final merge?)
              ListTile(
                key: GridCellDialogKeys.merge,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.call_merge),
                title: Text(l10n.gridMerge),
                subtitle: _mergeLabel == null ? null : Text(_mergeLabel!),
                onTap: () async {
                  final label = await merge();
                  if (label != null && mounted) {
                    setState(() => _mergeLabel = label);
                  }
                },
              ),
            section(l10n.gridCellNote),
            TextField(
              key: GridCellDialogKeys.note,
              controller: _note,
              minLines: 2,
              maxLines: 6,
              maxLength: GridLimits.maxNote,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                hintText: l10n.gridCellNoteHint,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          key: GridCellDialogKeys.clear,
          onPressed: () => Navigator.of(context).pop(
            GridCell(rowId: widget.cell.rowId, columnId: widget.cell.columnId),
          ),
          child: Text(l10n.gridCellClear),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: GridCellDialogKeys.save,
          onPressed: _save,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

/// Keys of the tag dialogs.
abstract final class GridTagDialogKeys {
  static const ValueKey<String> label = ValueKey('gridTag.label');
  static const ValueKey<String> save = ValueKey('gridTag.save');
  static const ValueKey<String> delete = ValueKey('gridTag.delete');
  static const ValueKey<String> add = ValueKey('gridTags.add');
  static ValueKey<String> color(GridCellColor color) =>
      ValueKey('gridTag.color.${color.name}');
  static ValueKey<String> row(String id) => ValueKey('gridTags.row.$id');
}

/// What the tag dialog decided.
sealed class GridTagEdit {
  const new();
}

final class GridTagSaved extends GridTagEdit {
  const new(this.label, this.color);

  final String label;
  final GridCellColor color;
}

final class GridTagDeleted extends GridTagEdit {
  const new();
}

/// Makes ([tag] null) or edits a tag; `null` when cancelled.
Future<GridTagEdit?> showGridTagDialog(BuildContext context, {GridTag? tag}) =>
    showDialog(
      context: context,
      builder: (_) => _GridTagDialog(tag: tag),
    );

class _GridTagDialog extends StatefulWidget {
  const new({this.tag});

  final GridTag? tag;

  @override
  State<_GridTagDialog> createState() => _GridTagDialogState();
}

class _GridTagDialogState extends State<_GridTagDialog> {
  late final _controller = TextEditingController(text: widget.tag?.label);
  late GridCellColor _color = widget.tag?.color ?? GridCellColor.blue;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _save() {
    final label = _controller.text.trim();
    if (label.isEmpty) return;
    Navigator.of(context).pop(GridTagSaved(label, _color));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(widget.tag == null ? l10n.gridTagNew : l10n.gridTagEdit),
      scrollable: true,
      content: SizedBox(
        width: AppSizes.readableMaxWidth,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              key: GridTagDialogKeys.label,
              controller: _controller,
              autofocus: true,
              maxLength: GridLimits.maxTagLabel,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: l10n.gridTagLabel),
              onSubmitted: (_) => _save(),
            ),
            const SizedBox(height: AppSpacing.sm),
            Text(l10n.gridTagColor, style: context.textTheme.labelLarge),
            const SizedBox(height: AppSpacing.xs),
            Wrap(
              children: [
                for (final c in GridCellColor.values)
                  ColorSwatchButton(
                    key: GridTagDialogKeys.color(c),
                    color: (c as GridCellColor?).swatch(context),
                    label: (c as GridCellColor?).label(l10n),
                    selected: c == _color,
                    onTap: () => setState(() => _color = c),
                  ),
              ],
            ),
          ],
        ),
      ),
      actions: [
        if (widget.tag != null)
          TextButton(
            key: GridTagDialogKeys.delete,
            onPressed: () => Navigator.of(context).pop(const GridTagDeleted()),
            child: Text(l10n.gridTagDelete),
          ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(
          key: GridTagDialogKeys.save,
          onPressed: _save,
          child: Text(l10n.save),
        ),
      ],
    );
  }
}

/// What the quick tag picker chose.
sealed class GridTagPick {
  const new();
}

/// A tag, or none ([id] null).
final class GridTagPicked extends GridTagPick {
  const new(this.id);

  final String? id;
}

/// "Yeni etiket".
final class GridTagPickNew extends GridTagPick {
  const new();
}

/// Keys of the quick tag picker.
abstract final class GridTagPickerKeys {
  static ValueKey<String> option(String? id) =>
      ValueKey('gridTagPicker.${id ?? 'none'}');
  static const ValueKey<String> add = ValueKey('gridTagPicker.add');
}

/// One tap in a tag column: pick a tag of the table, none, or a new one;
/// `null` when cancelled.
Future<GridTagPick?> showGridTagPicker(
  BuildContext context, {
  required List<GridTag> tags,
  required String? current,
}) {
  final l10n = context.l10n;
  return showDialog(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(l10n.gridCellTag),
      children: [
        ListTile(
          key: GridTagPickerKeys.option(null),
          leading: const Icon(Icons.block),
          title: Text(l10n.gridCellNoTag),
          selected: current == null,
          onTap: () => Navigator.of(context).pop(const GridTagPicked(null)),
        ),
        for (final t in tags)
          ListTile(
            key: GridTagPickerKeys.option(t.id),
            leading: Icon(
              Icons.label,
              color: (t.color as GridCellColor?).swatch(context),
            ),
            title: Text(t.label),
            selected: current == t.id,
            trailing: current == t.id ? const Icon(Icons.check) : null,
            onTap: () => Navigator.of(context).pop(GridTagPicked(t.id)),
          ),
        ListTile(
          key: GridTagPickerKeys.add,
          leading: const Icon(Icons.add),
          title: Text(l10n.gridTagNew),
          onTap: () => Navigator.of(context).pop(const GridTagPickNew()),
        ),
      ],
    ),
  );
}

/// Keys of the column type dialog.
abstract final class GridTypeDialogKeys {
  static ValueKey<String> option(GridCellType type) =>
      ValueKey('gridType.${type.name}');
}

/// Picks a column's [GridCellType]; `null` when cancelled.
Future<GridCellType?> showGridTypeDialog(
  BuildContext context,
  GridCellType current,
) {
  final l10n = context.l10n;
  (IconData, String, String) describe(GridCellType type) => switch (type) {
    GridCellType.text => (
      Icons.notes,
      l10n.gridTypeText,
      l10n.gridTypeTextHint,
    ),
    GridCellType.checkbox => (
      Icons.check_box_outlined,
      l10n.gridTypeCheckbox,
      l10n.gridTypeCheckboxHint,
    ),
    GridCellType.tag => (
      Icons.label_outline,
      l10n.gridTypeTag,
      l10n.gridTypeTagHint,
    ),
    GridCellType.date => (
      Icons.event_outlined,
      l10n.gridTypeDate,
      l10n.gridTypeDateHint,
    ),
  };
  return showDialog(
    context: context,
    builder: (context) => SimpleDialog(
      title: Text(l10n.gridColumnType),
      children: [
        for (final type in GridCellType.values)
          if (describe(type) case (final icon, final title, final hint))
            ListTile(
              key: GridTypeDialogKeys.option(type),
              leading: Icon(icon),
              title: Text(title),
              subtitle: Text(hint),
              selected: type == current,
              trailing: type == current ? const Icon(Icons.check) : null,
              onTap: () => Navigator.of(context).pop(type),
            ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          child: Text(
            l10n.gridMoreHint,
            style: context.textTheme.bodySmall?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    ),
  );
}

/// The table's tags: tap one to change or delete it, add new ones.
/// [onEdit] gets the tag (`null` = a new one).
class GridTagsDialog extends StatelessWidget {
  const new({required this.tags, required this.onEdit, super.key});

  final List<GridTag> tags;
  final Future<void> Function(GridTag? tag) onEdit;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.gridTags),
      scrollable: true,
      content: SizedBox(
        width: AppSizes.readableMaxWidth,
        child: tags.isEmpty
            ? Text(l10n.gridTagsEmpty)
            : Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  for (final t in tags)
                    ListTile(
                      key: GridTagDialogKeys.row(t.id),
                      contentPadding: EdgeInsets.zero,
                      title: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: GridTagChip(tag: t),
                      ),
                      trailing: const Icon(Icons.edit_outlined),
                      onTap: () => onEdit(t),
                    ),
                ],
              ),
      ),
      actions: [
        TextButton.icon(
          key: GridTagDialogKeys.add,
          icon: const Icon(Icons.add),
          label: Text(l10n.gridTagNew),
          onPressed: () => onEdit(null),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.done),
        ),
      ],
    );
  }
}
