import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/undo_snack_bar.dart';
import 'package:dijital_dunyam/features/tables/data/tables_providers.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_labels.dart';
import 'package:dijital_dunyam/features/tables/presentation/tables_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Key of a template in the "new table" sheet.
ValueKey<String> gridTemplateKey(GridKind kind) =>
    ValueKey('gridTemplate.${kind.name}');

/// Key of a saved template in the "new table" sheet.
ValueKey<String> savedTemplateKey(String id) => ValueKey('gridTemplate.$id');

/// Key of a saved template's delete button.
ValueKey<String> deleteTemplateKey(String id) =>
    ValueKey('gridTemplate.delete.$id');

/// Asks for a template (a saved one or a ready one), creates the table
/// (named after the template) and opens it in the editor.
Future<void> startNewGrid(BuildContext context) async {
  final l10n = context.l10n;
  final repo = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(gridRepositoryProvider);
  final router = GoRouter.of(context);
  final picked = await showModalBottomSheet<Object>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => const _TemplateSheet(),
  );
  final Grid grid;
  switch (picked) {
    case final Grid template:
      // A saved template: its lines, cells and look, ticks cleared.
      grid = await repo.duplicateGrid(
        template.id,
        name: template.name,
        clearChecks: true,
      );
    case final GridKind kind:
      final spec = GridTemplates.spec(l10n, kind);
      grid = await repo.createGrid(
        name: kind.label(l10n),
        kind: kind,
        rows: spec.rows,
        columns: spec.columns,
        columnTypes: spec.columnTypes,
        tags: spec.tags,
        cells: spec.cells,
        style: spec.style,
      );
    default:
      return;
  }
  unawaited(router.push(AppRoutes.table(grid.id)));
}

class _TemplateSheet extends ConsumerWidget {
  const new();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final accent = context.colors.tables;
    final saved = ref.watch(gridTemplatesProvider).value ?? const <Grid>[];
    const padding = EdgeInsets.symmetric(horizontal: AppSpacing.xl);

    Widget avatar(IconData icon) => CircleAvatar(
      backgroundColor: accent.withValues(alpha: AppOpacity.tint),
      foregroundColor: accent,
      child: Icon(icon),
    );

    Widget heading(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xl,
        AppSpacing.md,
        AppSpacing.xl,
        AppSpacing.xs,
      ),
      child: Text(
        text,
        style: context.textTheme.labelLarge?.copyWith(color: accent),
      ),
    );

    // Scrolls on short screens (landscape phone).
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              0,
              AppSpacing.xl,
              AppSpacing.sm,
            ),
            child: Text(
              l10n.tableTemplatePrompt,
              style: context.textTheme.titleLarge,
            ),
          ),
          if (saved.isNotEmpty) ...[
            heading(l10n.gridMyTemplates),
            for (final t in saved)
              ListTile(
                key: savedTemplateKey(t.id),
                contentPadding: padding,
                leading: avatar(t.kind.icon),
                title: Text(t.name),
                subtitle: Text(l10n.gridSize(t.rows.length, t.columns.length)),
                trailing: IconButton(
                  key: deleteTemplateKey(t.id),
                  tooltip: l10n.gridDeleteTemplate,
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () {
                    final repo = ref.read(gridRepositoryProvider);
                    unawaited(repo.deleteGrid(t.id));
                    showUndoSnackBar(
                      ScaffoldMessenger.of(context),
                      message: l10n.gridTemplateDeleted,
                      undoLabel: l10n.undo,
                      onUndo: () => unawaited(repo.restoreGrid(t.id)),
                    );
                  },
                ),
                onTap: () => Navigator.of(context).pop(t),
              ),
            heading(l10n.gridReadyTemplates),
          ],
          for (final kind in GridKind.values)
            ListTile(
              key: gridTemplateKey(kind),
              contentPadding: padding,
              leading: avatar(kind.icon),
              title: Text(kind.label(l10n)),
              subtitle: Text(kind.hint(l10n)),
              onTap: () => Navigator.of(context).pop(kind),
            ),
        ],
      ),
    );
  }
}
