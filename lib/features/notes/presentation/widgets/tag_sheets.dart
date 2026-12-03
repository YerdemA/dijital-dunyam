import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/utils/search_text.dart';
import 'package:dijital_dunyam/core/widgets/undo_snack_bar.dart';
import 'package:dijital_dunyam/features/notes/data/notes_providers.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/notes/domain/note_repository.dart';
import 'package:dijital_dunyam/features/notes/presentation/notes_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Picks the tags of one note. [onChanged] is called on every toggle.
Future<void> showTagPickerSheet(
  BuildContext context, {
  required Set<String> selected,
  required ValueChanged<Set<String>> onChanged,
}) {
  return showModalBottomSheet<void>(
    context: context,
    // Above the navigation bar, not inside the tab.
    useRootNavigator: true,
    useSafeArea: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => _TagPickerSheet(selected: selected, onChanged: onChanged),
  );
}

/// Rename and delete tags.
Future<void> showTagManageSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    // Above the navigation bar, not inside the tab.
    useRootNavigator: true,
    useSafeArea: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (_) => const _TagManageSheet(),
  );
}

/// Max height share of a tag sheet's list.
const double _listHeightFactor = 0.5;

class _TagPickerSheet extends ConsumerStatefulWidget {
  const new({required this.selected, required this.onChanged});

  final Set<String> selected;
  final ValueChanged<Set<String>> onChanged;

  @override
  ConsumerState<_TagPickerSheet> createState() => _TagPickerSheetState();
}

class _TagPickerSheetState extends ConsumerState<_TagPickerSheet> {
  final _query = TextEditingController();
  late Set<String> _selected = {...widget.selected};

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _toggle(String id) {
    setState(() {
      _selected = _selected.contains(id)
          ? (_selected.toSet()..remove(id))
          : {..._selected, id};
    });
    widget.onChanged(_selected);
  }

  Future<void> _create(String name) async {
    final tag = await ref.read(noteRepositoryProvider).createTag(name);
    if (!mounted) return;
    _query.clear();
    setState(() => _selected = {..._selected, tag.id});
    widget.onChanged(_selected);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final tags = ref.watch(noteTagsProvider).value ?? const <Tag>[];
    final query = _query.text.trim();
    final terms = SearchText.terms(query);
    final visible = [
      for (final tag in tags)
        if (terms.every(SearchText.normalize(tag.name).contains)) tag,
    ];
    final exact = tags.any(
      (t) => SearchText.normalize(t.name) == SearchText.normalize(query),
    );

    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(context).bottom + AppSpacing.lg,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: TextField(
              controller: _query,
              autofocus: true,
              decoration: InputDecoration(
                hintText: l10n.tagSearchHint,
                prefixIcon: const Icon(Icons.label_outline),
              ),
              onChanged: (_) => setState(() {}),
              onSubmitted: (value) {
                if (value.trim().isNotEmpty && !exact) {
                  unawaited(_create(value));
                }
              },
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * _listHeightFactor,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                if (query.isNotEmpty && !exact)
                  ListTile(
                    leading: const Icon(Icons.add),
                    title: Text(l10n.tagCreate(query)),
                    onTap: () => _create(query),
                  ),
                if (tags.isEmpty && query.isEmpty)
                  ListTile(title: Text(l10n.tagNoTags)),
                for (final tag in visible)
                  CheckboxListTile(
                    value: _selected.contains(tag.id),
                    title: Text(tag.name),
                    onChanged: (_) => _toggle(tag.id),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TagManageSheet extends ConsumerWidget {
  const new();

  Future<void> _rename(BuildContext context, WidgetRef ref, Tag tag) async {
    await showDialog<void>(
      context: context,
      builder: (_) => _RenameTagDialog(tag: tag),
    );
  }

  Future<void> _delete(BuildContext context, WidgetRef ref, Tag tag) async {
    final repo = ref.read(noteRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final filter = ref.read(notesFilterProvider.notifier);
    if (ref.read(notesFilterProvider).tagId == tag.id) filter.setTag(null);
    await repo.deleteTag(tag.id);
    showUndoSnackBar(
      messenger,
      message: l10n.tagDeleted,
      undoLabel: l10n.undo,
      onUndo: () => unawaited(repo.restoreTag(tag.id)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final tags = ref.watch(noteTagsProvider).value ?? const <Tag>[];
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Text(
              l10n.notesManageTags,
              style: context.textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * _listHeightFactor,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                if (tags.isEmpty) ListTile(title: Text(l10n.tagNoTags)),
                for (final tag in tags)
                  ListTile(
                    leading: const Icon(Icons.label_outline),
                    title: Text(tag.name),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: l10n.tagRename,
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _rename(context, ref, tag),
                        ),
                        IconButton(
                          tooltip: l10n.tagDelete,
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _delete(context, ref, tag),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RenameTagDialog extends ConsumerStatefulWidget {
  const new({required this.tag});

  final Tag tag;

  @override
  ConsumerState<_RenameTagDialog> createState() => _RenameTagDialogState();
}

class _RenameTagDialogState extends ConsumerState<_RenameTagDialog> {
  late final _name = TextEditingController(text: widget.tag.name);
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    try {
      await ref.read(noteRepositoryProvider).renameTag(widget.tag.id, name);
      if (mounted) Navigator.of(context).pop();
    } on TagNameTakenException {
      setState(() => _error = context.l10n.tagNameExists);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return AlertDialog(
      title: Text(l10n.tagRename),
      content: TextField(
        controller: _name,
        autofocus: true,
        decoration: InputDecoration(
          labelText: l10n.tagNameLabel,
          errorText: _error,
        ),
        onSubmitted: (_) => _save(),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancel),
        ),
        FilledButton(onPressed: _save, child: Text(l10n.save)),
      ],
    );
  }
}
