import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/layout/breakpoints.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/empty_state.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/core/widgets/undo_snack_bar.dart';
import 'package:dijital_dunyam/features/lists/data/lists_providers.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:dijital_dunyam/features/lists/presentation/collection_page.dart';
import 'package:dijital_dunyam/features/lists/presentation/list_labels.dart';
import 'package:dijital_dunyam/features/lists/presentation/lists_providers.dart';
import 'package:dijital_dunyam/features/lists/presentation/widgets/collection_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

enum _ListMenuAction { edit, delete }

/// All lists (books, films...) with their progress.
///
/// From [Breakpoints.expanded] on, a list-detail layout: lists on the left,
/// the selected list's items on the right.
class ListsPage extends ConsumerStatefulWidget {
  const new({super.key});

  static const ValueKey<String> newListKey = ValueKey('lists.new');
  static ValueKey<String> tileKey(String id) => ValueKey('lists.tile.$id');

  @override
  ConsumerState<ListsPage> createState() => _ListsPageState();
}

class _ListsPageState extends ConsumerState<ListsPage> {
  /// Selected list of the two-pane layout.
  String? _selectedId;

  bool get _isTwoPane =>
      MediaQuery.sizeOf(context).width >= Breakpoints.expanded;

  void _open(String id) {
    if (_isTwoPane) {
      setState(() => _selectedId = id);
    } else {
      unawaited(context.push(AppRoutes.collection(id)));
    }
  }

  Future<void> _create() async {
    final result = await showCollectionDialog(context);
    if (result == null || !mounted) return;
    final collection = await ref
        .read(collectionRepositoryProvider)
        .createCollection(name: result.name, template: result.template);
    if (mounted) _open(collection.id);
  }

  Future<void> _openMenu(Collection collection, Offset? position) async {
    final l10n = context.l10n;
    final entries = <(_ListMenuAction, IconData, String)>[
      (_ListMenuAction.edit, Icons.edit_outlined, l10n.editList),
      (_ListMenuAction.delete, Icons.delete_outline, l10n.listDelete),
    ];
    final _ListMenuAction? action;
    if (position != null) {
      final overlay =
          Overlay.of(context).context.findRenderObject()! as RenderBox;
      action = await showMenu<_ListMenuAction>(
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
      action = await showModalBottomSheet<_ListMenuAction>(
        context: context,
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

    final repo = ref.read(collectionRepositoryProvider);
    switch (action) {
      case _ListMenuAction.edit:
        final result = await showCollectionDialog(context, initial: collection);
        if (result != null) {
          await repo.updateCollection(
            collection.copyWith(name: result.name, template: result.template),
          );
        }
      case _ListMenuAction.delete:
        final messenger = ScaffoldMessenger.of(context);
        await repo.deleteCollection(collection.id);
        showUndoSnackBar(
          messenger,
          message: l10n.listDeleted,
          undoLabel: l10n.undo,
          onUndo: () => unawaited(repo.restoreCollection(collection.id)),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final summaries = ref.watch(collectionSummariesProvider);

    return PageShortcuts(
      onNew: _create,
      onEscape: () => Navigator.of(context).maybePop(),
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.libraryListsTitle),
          actions: [
            IconButton(
              key: ListsPage.newListKey,
              tooltip: l10n.newList,
              icon: const Icon(Icons.playlist_add),
              onPressed: _create,
            ),
          ],
        ),
        body: switch (summaries) {
          AsyncData(value: final list) when list.isEmpty => EmptyState(
            icon: Icons.collections_bookmark_outlined,
            message: l10n.listsEmptyMessage,
            accentColor: context.colors.lists,
            actionLabel: l10n.emptyAddFirst,
            onAction: _create,
          ),
          AsyncData(value: final list) when _isTwoPane => _twoPane(list),
          AsyncData(value: final list) => _listView(
            list,
            maxWidth: AppSizes.editorMaxWidth,
          ),
          AsyncError(:final error) => Center(child: Text('$error')),
          _ => const SizedBox.shrink(),
        },
      ),
    );
  }

  Widget _listView(
    List<CollectionSummary> list, {
    required double maxWidth,
    String? selectedId,
  }) {
    return Scrollbar(
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xxxl * 2,
        ),
        itemCount: list.length,
        separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
        itemBuilder: (context, i) {
          final summary = list[i];
          final id = summary.collection.id;
          return Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: _CollectionTile(
                key: ListsPage.tileKey(id),
                summary: summary,
                selected: id == selectedId,
                onTap: () => _open(id),
                onMenu: (position) => _openMenu(summary.collection, position),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _twoPane(List<CollectionSummary> list) {
    // Keep the selection valid (first list by default, or after a delete).
    final selected =
        list
            .where((s) => s.collection.id == _selectedId)
            .firstOrNull
            ?.collection
            .id ??
        list.first.collection.id;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: AppSizes.listPaneWidth,
          child: _listView(
            list,
            maxWidth: AppSizes.listPaneWidth,
            selectedId: selected,
          ),
        ),
        const VerticalDivider(
          width: AppSizes.hairline,
          thickness: AppSizes.hairline,
        ),
        Expanded(
          child: CollectionPage(
            key: ValueKey(selected),
            collectionId: selected,
            embedded: true,
          ),
        ),
      ],
    );
  }
}

class _CollectionTile extends StatelessWidget {
  const new({
    required this.summary,
    required this.onTap,
    required this.onMenu,
    this.selected = false,
    super.key,
  });

  final CollectionSummary summary;
  final bool selected;
  final VoidCallback onTap;
  final Future<void> Function(Offset? position) onMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final accent = context.colors.lists;
    final c = summary.collection;
    final total = summary.itemCount;
    return Card(
      margin: EdgeInsets.zero,
      color: selected ? context.colorScheme.secondaryContainer : null,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: () => unawaited(onMenu(null)),
        onSecondaryTapUp: (d) => unawaited(onMenu(d.globalPosition)),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              CircleAvatar(
                radius: AppSizes.minTapTarget / 2,
                backgroundColor: accent.withValues(alpha: 0.15),
                foregroundColor: accent,
                child: Icon(c.template.icon),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: AppSpacing.xs,
                  children: [
                    Text(c.name, style: context.textTheme.titleMedium),
                    Text(
                      total == 0
                          ? l10n.listEmpty
                          : l10n.listProgress(summary.doneCount, total),
                      style: context.textTheme.bodyMedium?.copyWith(
                        color: context.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    if (total > 0)
                      ClipRRect(
                        borderRadius: context.shapes.smAll,
                        child: LinearProgressIndicator(
                          value: summary.doneCount / total,
                          color: accent,
                          backgroundColor: accent.withValues(alpha: 0.15),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Icon(
                Icons.chevron_right,
                color: context.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
