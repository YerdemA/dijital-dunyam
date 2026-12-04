import 'dart:async';

import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/diagrams/data/diagrams_providers.dart';
import 'package:dijital_dunyam/features/diagrams/domain/diagram.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/diagram_labels.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Key of a template in the "new diagram" sheet.
ValueKey<String> diagramTemplateKey(DiagramKind kind) =>
    ValueKey('diagramTemplate.${kind.name}');

/// Asks for a template, creates the diagram (named after the template) and
/// opens it in the editor.
Future<void> startNewDiagram(BuildContext context) async {
  final l10n = context.l10n;
  final repo = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(diagramRepositoryProvider);
  final router = GoRouter.of(context);
  final kind = await showModalBottomSheet<DiagramKind>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => const _TemplateSheet(),
  );
  if (kind == null) return;
  final diagram = await repo.createDiagram(
    name: kind.label(l10n),
    kind: kind,
    doc: DiagramTemplates.doc(l10n, kind, newId),
  );
  unawaited(router.push(AppRoutes.diagram(diagram.id)));
}

class _TemplateSheet extends StatelessWidget {
  const new();

  /// Everyday templates first; software ones in their own group.
  static const List<DiagramKind> _everyday = [
    DiagramKind.blank,
    DiagramKind.steps,
    DiagramKind.flow,
    DiagramKind.mindMap,
    DiagramKind.decision,
    DiagramKind.board,
    DiagramKind.familyTree,
    DiagramKind.orgChart,
    DiagramKind.presentation,
  ];
  static final List<DiagramKind> _software = [
    for (final k in DiagramKind.values)
      if (k.isSoftware) k,
  ];

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final accent = context.colors.diagrams;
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
              l10n.diagramTemplatePrompt,
              style: context.textTheme.titleLarge,
            ),
          ),
          for (final (title, kinds) in [
            (l10n.diagramTemplatesEveryday, _everyday),
            (l10n.diagramTemplatesSoftware, _software),
          ]) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.xl,
                AppSpacing.md,
                AppSpacing.xl,
                AppSpacing.xs,
              ),
              child: Text(
                title,
                style: context.textTheme.labelLarge?.copyWith(
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            for (final kind in kinds)
              ListTile(
                key: diagramTemplateKey(kind),
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xl,
                ),
                leading: CircleAvatar(
                  backgroundColor: accent.withValues(alpha: AppOpacity.tint),
                  foregroundColor: accent,
                  child: Icon(kind.icon),
                ),
                title: Text(kind.label(l10n)),
                subtitle: Text(kind.hint(l10n)),
                onTap: () => Navigator.of(context).pop(kind),
              ),
          ],
        ],
      ),
    );
  }
}
