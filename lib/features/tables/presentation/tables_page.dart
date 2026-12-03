import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/empty_state.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/core/widgets/undo_snack_bar.dart';
import 'package:dijital_dunyam/features/tables/data/tables_providers.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_labels.dart';
import 'package:dijital_dunyam/features/tables/presentation/new_grid_flow.dart';
import 'package:dijital_dunyam/features/tables/presentation/tables_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The user's tables (inside the Library tab).
class TablesPage extends ConsumerWidget {
  const new({super.key});

  static const ValueKey<String> newTableKey = ValueKey('tables.new');
  static ValueKey<String> cardKey(String id) => ValueKey('tables.card.$id');

  Future<void> _openMenu(
    BuildContext context,
    WidgetRef ref,
    Grid grid,
    Offset position,
  ) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(gridRepositoryProvider);
    final overlay =
        Overlay.of(context, rootOverlay: true).context.findRenderObject()!
            as RenderBox;
    final delete = await showMenu<bool>(
      context: context,
      useRootNavigator: true,
      position: RelativeRect.fromRect(
        position & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem(
          value: true,
          child: ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text(l10n.tableDelete),
          ),
        ),
      ],
    );
    if (delete != true) return;
    await repo.deleteGrid(grid.id);
    showUndoSnackBar(
      messenger,
      message: l10n.tableDeleted,
      undoLabel: l10n.undo,
      onUndo: () => unawaited(repo.restoreGrid(grid.id)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final grids = ref.watch(gridsProvider);

    final body = switch (grids) {
      AsyncData(value: final list) when list.isEmpty => EmptyState(
        icon: Icons.table_chart_outlined,
        message: l10n.emptyTablesMessage,
        accentColor: context.colors.tables,
        actionLabel: l10n.emptyAddFirst,
        onAction: () => startNewGrid(context),
      ),
      AsyncData(value: final list) => Scrollbar(
        child: ListView.separated(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.xxxl * 2,
          ),
          itemCount: list.length,
          separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
          itemBuilder: (context, i) => Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: AppSizes.editorMaxWidth,
              ),
              child: _GridCard(
                key: cardKey(list[i].id),
                grid: list[i],
                onTap: () =>
                    GoRouter.of(context).push(AppRoutes.table(list[i].id)),
                onMenu: (position) =>
                    _openMenu(context, ref, list[i], position),
              ),
            ),
          ),
        ),
      ),
      AsyncError(:final error) => Center(child: Text('$error')),
      _ => const SizedBox.shrink(),
    };

    return PageShortcuts(
      onNew: () => startNewGrid(context),
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.libraryTablesTitle),
          actions: [
            IconButton(
              key: newTableKey,
              tooltip: l10n.newTable,
              icon: const Icon(Icons.add),
              onPressed: () => startNewGrid(context),
            ),
          ],
        ),
        body: body,
      ),
    );
  }
}

class _GridCard extends StatelessWidget {
  const new({
    required this.grid,
    required this.onTap,
    required this.onMenu,
    super.key,
  });

  final Grid grid;
  final VoidCallback onTap;
  final ValueChanged<Offset> onMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final accent = context.colors.tables;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: GestureDetector(
        onSecondaryTapDown: (d) => onMenu(d.globalPosition),
        onLongPressStart: (d) => onMenu(d.globalPosition),
        child: ListTile(
          onTap: onTap,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.lg,
            vertical: AppSpacing.sm,
          ),
          leading: CircleAvatar(
            backgroundColor: accent.withValues(alpha: 0.15),
            foregroundColor: accent,
            child: Icon(grid.kind.icon),
          ),
          title: Text(grid.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          subtitle: Text(l10n.gridSize(grid.rows.length, grid.columns.length)),
          trailing: const Icon(Icons.chevron_right),
        ),
      ),
    );
  }
}
