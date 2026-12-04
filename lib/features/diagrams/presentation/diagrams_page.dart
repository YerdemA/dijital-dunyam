import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/empty_state.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/core/widgets/undo_snack_bar.dart';
import 'package:dijital_dunyam/features/diagrams/data/diagrams_providers.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/diagram_labels.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/diagrams_providers.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/new_diagram_flow.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The user's diagrams (inside the Library tab).
class DiagramsPage extends ConsumerWidget {
  const new({super.key});

  static const ValueKey<String> newKey = ValueKey('diagrams.new');
  static ValueKey<String> cardKey(String id) => ValueKey('diagrams.card.$id');
  static const ValueKey<String> deleteKey = ValueKey('diagrams.delete');

  Future<void> _openMenu(
    BuildContext context,
    WidgetRef ref,
    Diagram diagram,
    Offset position,
  ) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(diagramRepositoryProvider);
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
          key: deleteKey,
          value: true,
          child: ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text(l10n.diagramDelete),
          ),
        ),
      ],
    );
    if (delete != true) return;
    await repo.deleteDiagram(diagram.id);
    showUndoSnackBar(
      messenger,
      message: l10n.diagramDeleted,
      undoLabel: l10n.undo,
      onUndo: () => unawaited(repo.restoreDiagram(diagram.id)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final diagrams = ref.watch(diagramsProvider);

    final body = switch (diagrams) {
      AsyncData(value: final list) when list.isEmpty => EmptyState(
        icon: Icons.account_tree_outlined,
        message: l10n.emptyDiagramsMessage,
        accentColor: context.colors.diagrams,
        actionLabel: l10n.emptyAddFirst,
        onAction: () => startNewDiagram(context),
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
              child: _DiagramCard(
                key: cardKey(list[i].id),
                diagram: list[i],
                onTap: () =>
                    GoRouter.of(context).push(AppRoutes.diagram(list[i].id)),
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
      onNew: () => startNewDiagram(context),
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.libraryDiagramsTitle),
          actions: [
            IconButton(
              key: newKey,
              tooltip: l10n.newDiagram,
              icon: const Icon(Icons.add),
              onPressed: () => startNewDiagram(context),
            ),
          ],
        ),
        body: body,
      ),
    );
  }
}

class _DiagramCard extends StatelessWidget {
  const new({
    required this.diagram,
    required this.onTap,
    required this.onMenu,
    super.key,
  });

  final Diagram diagram;
  final VoidCallback onTap;
  final ValueChanged<Offset> onMenu;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final accent = context.colors.diagrams;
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
            backgroundColor: accent.withValues(alpha: AppOpacity.tint),
            foregroundColor: accent,
            child: Icon(diagram.kind.icon),
          ),
          title: Text(
            diagram.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          subtitle: Text(l10n.diagramBoxCount(diagram.doc.nodes.length)),
          trailing: const Icon(Icons.chevron_right),
        ),
      ),
    );
  }
}
