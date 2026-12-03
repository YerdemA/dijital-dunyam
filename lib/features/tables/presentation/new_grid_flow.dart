import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/tables/data/tables_providers.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_labels.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Key of a template in the "new table" sheet.
ValueKey<String> gridTemplateKey(GridKind kind) =>
    ValueKey('gridTemplate.${kind.name}');

/// Asks for a template, creates the table (named after the template) and
/// opens it in the editor.
Future<void> startNewGrid(BuildContext context) async {
  final l10n = context.l10n;
  final repo = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(gridRepositoryProvider);
  final router = GoRouter.of(context);
  final kind = await showModalBottomSheet<GridKind>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => const _TemplateSheet(),
  );
  if (kind == null) return;
  final lines = GridTemplates.lines(l10n, kind);
  final grid = await repo.createGrid(
    name: kind.label(l10n),
    kind: kind,
    rows: lines.rows,
    columns: lines.columns,
  );
  unawaited(router.push(AppRoutes.table(grid.id)));
}

class _TemplateSheet extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final accent = context.colors.tables;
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
          for (final kind in GridKind.values)
            ListTile(
              key: gridTemplateKey(kind),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xl,
              ),
              leading: CircleAvatar(
                backgroundColor: accent.withValues(alpha: 0.15),
                foregroundColor: accent,
                child: Icon(kind.icon),
              ),
              title: Text(kind.label(l10n)),
              subtitle: Text(kind.hint(l10n)),
              onTap: () => Navigator.of(context).pop(kind),
            ),
        ],
      ),
    );
  }
}
