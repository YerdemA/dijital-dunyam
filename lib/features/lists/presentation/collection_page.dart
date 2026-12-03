import 'dart:async';
import 'dart:math' as math;

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/empty_state.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/core/widgets/undo_snack_bar.dart';
import 'package:dijital_dunyam/features/lists/data/lists_providers.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:dijital_dunyam/features/lists/presentation/list_labels.dart';
import 'package:dijital_dunyam/features/lists/presentation/lists_providers.dart';
import 'package:dijital_dunyam/features/lists/presentation/widgets/item_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The items of one list as a cover grid.
class CollectionPage extends ConsumerStatefulWidget {
  const new({required this.collectionId, this.embedded = false, super.key});

  final String collectionId;

  /// Shown as the detail pane of the two-pane lists layout: no back button
  /// and no autofocus (the lists pane owns the page shortcuts).
  final bool embedded;

  static const ValueKey<String> searchKey = ValueKey('collection.search');
  static const ValueKey<String> newItemKey = ValueKey('collection.new');
  static ValueKey<String> statusChipKey(ItemStatus? status) =>
      ValueKey('collection.status.${status?.name ?? 'all'}');
  static ValueKey<String> cardKey(String id) => ValueKey('collection.card.$id');

  @override
  ConsumerState<CollectionPage> createState() => _CollectionPageState();
}

class _CollectionPageState extends ConsumerState<CollectionPage> {
  final _search = TextEditingController();
  final _searchFocus = FocusNode();

  String get _id => widget.collectionId;

  @override
  void dispose() {
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  void _newItem() => unawaited(context.push(AppRoutes.newItem(_id)));

  /// Esc: clear the search first, then go back (not when embedded).
  void _escape() {
    if (_search.text.isNotEmpty) {
      _search.clear();
      ref.read(itemsFilterProvider(_id).notifier).setQuery('');
      return;
    }
    if (!widget.embedded) Navigator.of(context).maybePop();
  }

  Future<void> _openMenu(
    Collection collection,
    CollectionItem item,
    Offset? position,
  ) async {
    final l10n = context.l10n;
    // Status shortcuts + delete; `null` value = delete.
    final entries = <(ItemStatus?, IconData, String)>[
      for (final status in ItemStatus.values)
        (status, status.icon, collection.template.statusLabel(l10n, status)),
      (null, Icons.delete_outline, l10n.itemDelete),
    ];
    final ({ItemStatus? status})? choice;
    if (position != null) {
      final overlay =
          Overlay.of(context).context.findRenderObject()! as RenderBox;
      choice = await showMenu<({ItemStatus? status})>(
        context: context,
        useRootNavigator: true,
        position: RelativeRect.fromRect(
          position & Size.zero,
          Offset.zero & overlay.size,
        ),
        items: [
          for (final (status, icon, label) in entries)
            CheckedPopupMenuItem(
              value: (status: status),
              checked: status != null && status == item.status,
              child: ListTile(leading: Icon(icon), title: Text(label)),
            ),
        ],
      );
    } else {
      choice = await showModalBottomSheet<({ItemStatus? status})>(
        context: context,
        useRootNavigator: true,
        useSafeArea: true,
        showDragHandle: true,
        builder: (context) => Padding(
          padding: const EdgeInsets.only(bottom: AppSpacing.lg),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final (status, icon, label) in entries)
                ListTile(
                  leading: Icon(icon),
                  title: Text(label),
                  selected: status != null && status == item.status,
                  trailing: status != null && status == item.status
                      ? const Icon(Icons.check)
                      : null,
                  onTap: () => Navigator.of(context).pop((status: status)),
                ),
            ],
          ),
        ),
      );
    }
    if (choice == null || !mounted) return;

    final repo = ref.read(collectionRepositoryProvider);
    final status = choice.status;
    if (status == null) {
      final messenger = ScaffoldMessenger.of(context);
      await repo.deleteItem(item.id);
      showUndoSnackBar(
        messenger,
        message: l10n.itemDeleted,
        undoLabel: l10n.undo,
        onUndo: () => unawaited(repo.restoreItem(item.id)),
      );
    } else if (status != item.status) {
      await repo.updateItem(item.copyWith(status: status));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final collection = ref.watch(collectionProvider(_id));
    final filter = ref.watch(itemsFilterProvider(_id));
    final items = ref.watch(filteredItemsProvider(_id));
    final filterNotifier = ref.read(itemsFilterProvider(_id).notifier);

    final c = collection.value;
    if (c == null) {
      // Loading, or the list was deleted (e.g. from another window).
      return Scaffold(
        appBar: AppBar(automaticallyImplyLeading: !widget.embedded),
      );
    }
    final isFiltered = filter.query.trim().isNotEmpty || filter.status != null;

    return PageShortcuts(
      autofocus: !widget.embedded,
      onNew: _newItem,
      onSearch: _searchFocus.requestFocus,
      onEscape: _escape,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: !widget.embedded,
          title: Text(c.name),
          actions: [
            IconButton(
              key: CollectionPage.newItemKey,
              tooltip: l10n.newItem,
              icon: const Icon(Icons.add_circle_outline),
              onPressed: _newItem,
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
                    key: CollectionPage.searchKey,
                    controller: _search,
                    focusNode: _searchFocus,
                    hintText: l10n.itemsSearchHint,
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
                            filterNotifier.setQuery('');
                          },
                        ),
                    ],
                    onChanged: filterNotifier.setQuery,
                  ),
                ),
              ),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: Row(
                spacing: AppSpacing.sm,
                children: [
                  for (final status in <ItemStatus?>[
                    null,
                    ...ItemStatus.values,
                  ])
                    ChoiceChip(
                      key: CollectionPage.statusChipKey(status),
                      label: Text(
                        status == null
                            ? l10n.itemsAllStatuses
                            : c.template.statusLabel(l10n, status),
                      ),
                      selected: filter.status == status,
                      onSelected: (_) => filterNotifier.setStatus(status),
                    ),
                ],
              ),
            ),
            Expanded(
              child: switch (items) {
                AsyncData(value: final list) when list.isEmpty =>
                  isFiltered
                      ? EmptyState(
                          icon: Icons.search_off,
                          message: l10n.itemsNoResults,
                          accentColor: context.colors.lists,
                        )
                      : EmptyState(
                          icon: c.template.icon,
                          message: l10n.itemsEmptyMessage,
                          accentColor: context.colors.lists,
                          actionLabel: l10n.emptyAddFirst,
                          onAction: _newItem,
                        ),
                AsyncData(value: final list) => _CoverGrid(
                  items: [
                    for (final item in list)
                      ItemCard(
                        key: CollectionPage.cardKey(item.id),
                        item: item,
                        template: c.template,
                        onTap: () => context.push(AppRoutes.item(_id, item.id)),
                        onMenu: (position) =>
                            unawaited(_openMenu(c, item, position)),
                      ),
                  ],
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

/// Rows of equally wide cover cards, built lazily.
class _CoverGrid extends StatelessWidget {
  const new({required this.items});

  final List<Widget> items;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth - 2 * AppSpacing.lg;
        final columns = math.max(
          1,
          ((width + AppSpacing.md) /
                  (AppSizes.coverCardMinWidth + AppSpacing.md))
              .floor(),
        );
        final rows = (items.length / columns).ceil();
        return Scrollbar(
          child: ListView.builder(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.xxxl * 2,
            ),
            itemCount: rows,
            itemBuilder: (context, row) => Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.lg),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: AppSpacing.md,
                children: [
                  for (var c = 0; c < columns; c++)
                    Expanded(
                      child: row * columns + c < items.length
                          ? items[row * columns + c]
                          : const SizedBox.shrink(),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
