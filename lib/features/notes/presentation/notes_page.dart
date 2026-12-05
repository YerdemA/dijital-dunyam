import 'dart:async';
import 'dart:math' as math;

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/empty_state.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/core/widgets/undo_snack_bar.dart';
import 'package:dijital_dunyam/features/notes/data/notes_providers.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/notes/presentation/notes_providers.dart';
import 'package:dijital_dunyam/features/notes/presentation/widgets/note_card.dart';
import 'package:dijital_dunyam/features/notes/presentation/widgets/note_color_sheet.dart';
import 'package:dijital_dunyam/features/notes/presentation/widgets/tag_sheets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum _NoteMenuAction { pin, color, delete }

/// Notes grid with search and tag filter.
class NotesPage extends ConsumerStatefulWidget {
  const new({super.key});

  static const ValueKey<String> searchKey = ValueKey('notes.search');
  static const ValueKey<String> newNoteKey = ValueKey('notes.new');
  static ValueKey<String> cardKey(String id) => ValueKey('notes.card.$id');
  static ValueKey<String> tagChipKey(String? id) =>
      ValueKey('notes.tag.${id ?? 'all'}');

  @override
  ConsumerState<NotesPage> createState() => _NotesPageState();
}

class _NotesPageState extends ConsumerState<NotesPage> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _openNote(String id) => unawaited(context.push(AppRoutes.note(id)));

  void _newNote() => unawaited(context.push(AppRoutes.newNote));

  /// Esc: clear the search first, then go back.
  void _escape() {
    if (_search.text.isNotEmpty) {
      _search.clear();
      ref.read(notesFilterProvider.notifier).setQuery('');
      return;
    }
    Navigator.of(context).maybePop();
  }

  Future<void> _openMenu(Note note, Offset? position) async {
    final l10n = context.l10n;
    final entries = <(_NoteMenuAction, IconData, String)>[
      (
        _NoteMenuAction.pin,
        note.isPinned ? Icons.push_pin : Icons.push_pin_outlined,
        note.isPinned ? l10n.noteUnpin : l10n.notePin,
      ),
      (_NoteMenuAction.color, Icons.palette_outlined, l10n.noteColor),
      (_NoteMenuAction.delete, Icons.delete_outline, l10n.noteDelete),
    ];

    final _NoteMenuAction? action;
    if (position != null) {
      // Desktop: context menu at the pointer.
      final overlay =
          Overlay.of(context).context.findRenderObject()! as RenderBox;
      action = await showMenu<_NoteMenuAction>(
        context: context,
        useRootNavigator: true,
        position: RelativeRect.fromRect(
          position & Size.zero,
          Offset.zero & overlay.size,
        ),
        items: [
          for (final (value, icon, label) in entries)
            PopupMenuItem(
              value: value,
              child: ListTile(leading: Icon(icon), title: Text(label)),
            ),
        ],
      );
    } else {
      action = await showModalBottomSheet<_NoteMenuAction>(
        context: context,
        // Above the navigation bar, not inside the tab.
        useRootNavigator: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (context) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (value, icon, label) in entries)
                ListTile(
                  leading: Icon(icon),
                  title: Text(label),
                  onTap: () => Navigator.of(context).pop(value),
                ),
            ],
          ),
        ),
      );
    }
    if (action == null || !mounted) return;

    final repo = ref.read(noteRepositoryProvider);
    switch (action) {
      case _NoteMenuAction.pin:
        await repo.updateNote(note.copyWith(isPinned: !note.isPinned));
      case _NoteMenuAction.color:
        final choice = await showNoteColorSheet(context, current: note.color);
        if (choice != null) {
          await repo.updateNote(note.copyWith(color: choice.color));
        }
      case _NoteMenuAction.delete:
        final messenger = ScaffoldMessenger.of(context);
        await repo.deleteNote(note.id);
        showUndoSnackBar(
          messenger,
          message: l10n.noteDeleted,
          undoLabel: l10n.undo,
          onUndo: () => unawaited(repo.restoreNote(note.id)),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final filter = ref.watch(notesFilterProvider);
    final tags = ref.watch(noteTagsProvider).value ?? const <Tag>[];
    final notes = ref.watch(filteredNotesProvider);
    final isFiltered = filter.query.trim().isNotEmpty || filter.tagId != null;

    return PageShortcuts(
      onNew: _newNote,
      onSearch: _searchFocus.requestFocus,
      onEscape: _escape,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.libraryNotesTitle),
          actions: [
            IconButton(
              key: NotesPage.newNoteKey,
              tooltip: l10n.newNote,
              icon: const Icon(Icons.edit_square),
              onPressed: _newNote,
            ),
            IconButton(
              tooltip: l10n.notesManageTags,
              icon: const Icon(Icons.label_outline),
              onPressed: () => showTagManageSheet(context),
            ),
          ],
        ),
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.sm,
                AppSpacing.lg,
                AppSpacing.sm,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSizes.searchBarMaxWidth,
                  ),
                  child: SearchBar(
                    key: NotesPage.searchKey,
                    controller: _search,
                    focusNode: _searchFocus,
                    hintText: l10n.notesSearchHint,
                    leading: const Icon(Icons.search),
                    elevation: const WidgetStatePropertyAll(0),
                    trailing: [
                      if (filter.query.isNotEmpty)
                        IconButton(
                          tooltip: MaterialLocalizations.of(context)
                              .deleteButtonTooltip,
                          icon: const Icon(Icons.close),
                          onPressed: () {
                            _search.clear();
                            ref.read(notesFilterProvider.notifier).setQuery('');
                          },
                        ),
                    ],
                    onChanged: ref.read(notesFilterProvider.notifier).setQuery,
                  ),
                ),
              ),
            ),
            if (tags.isNotEmpty)
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: Row(
                  spacing: AppSpacing.sm,
                  children: [
                    for (final tag in <Tag?>[null, ...tags])
                      ChoiceChip(
                        key: NotesPage.tagChipKey(tag?.id),
                        label: Text(tag?.name ?? l10n.notesAllTags),
                        selected: filter.tagId == tag?.id,
                        onSelected: (_) => ref
                            .read(notesFilterProvider.notifier)
                            .setTag(tag?.id),
                      ),
                  ],
                ),
              ),
            Expanded(
              child: switch (notes) {
                AsyncData(value: final list) when list.isEmpty =>
                  isFiltered
                      ? EmptyState(
                          icon: Icons.search_off,
                          message: l10n.notesNoResults,
                          accentColor: context.colors.notes,
                        )
                      : EmptyState(
                          icon: Icons.sticky_note_2_outlined,
                          message: l10n.notesEmptyMessage,
                          accentColor: context.colors.notes,
                          actionLabel: l10n.emptyAddFirst,
                          onAction: _newNote,
                        ),
                AsyncData(value: final list) => _NotesGrid(
                  notes: list,
                  tagNames: {for (final t in tags) t.id: t.name},
                  onOpen: _openNote,
                  onMenu: _openMenu,
                ),
                AsyncError(:final error) => Center(child: Text('$error')),
                _ => const SizedBox.shrink(),
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _NotesGrid extends StatelessWidget {
  const new({
    required this.notes,
    required this.tagNames,
    required this.onOpen,
    required this.onMenu,
  });

  final List<Note> notes;
  final Map<String, String> tagNames;
  final ValueChanged<String> onOpen;
  final Future<void> Function(Note, Offset?) onMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final pinned = notes.where((n) => n.isPinned).toList();
    final others = notes.where((n) => !n.isPinned).toList();

    Widget header(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xs,
        AppSpacing.md,
        AppSpacing.xs,
        AppSpacing.sm,
      ),
      child: Text(
        text,
        style: context.textTheme.labelLarge?.copyWith(
          color: context.colorScheme.onSurfaceVariant,
        ),
      ),
    );

    Widget card(Note note) => NoteCard(
      key: NotesPage.cardKey(note.id),
      note: note,
      tagNames: tagNames,
      onTap: () => onOpen(note.id),
      onMenu: (position) => unawaited(onMenu(note, position)),
    );

    // Blocks of masonry built lazily: thousands of notes open fast.
    List<Widget> grid(List<Note> list) => [
      for (var i = 0; i < list.length; i += _blockSize)
        Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
          child: _Masonry(
            children: [
              for (final note in list.skip(i).take(_blockSize)) card(note),
            ],
          ),
        ),
    ];

    final children = <Widget>[
      if (pinned.isNotEmpty) ...[
        header(l10n.notesPinnedHeader),
        ...grid(pinned),
        if (others.isNotEmpty) header(l10n.notesOthersHeader),
      ] else
        const SizedBox(height: AppSpacing.sm),
      ...grid(others),
    ];

    return Scrollbar(
      child: ListView.builder(
        // Room for the shell's floating "+" button.
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          0,
          AppSpacing.lg,
          AppSpacing.xxxl * 2,
        ),
        itemCount: children.length,
        itemBuilder: (context, i) => children[i],
      ),
    );
  }

  /// Notes per lazily built block.
  static const int _blockSize = 24;
}

/// Columns of cards, filled left to right so reading order is kept.
class _Masonry extends StatelessWidget {
  const new({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = math.max(
          1,
          (constraints.maxWidth / AppSizes.noteCardMinWidth).floor(),
        );
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: AppSpacing.sm,
          children: [
            for (var c = 0; c < columns; c++)
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: AppSpacing.sm,
                  children: [
                    for (var i = c; i < children.length; i += columns)
                      children[i],
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}
