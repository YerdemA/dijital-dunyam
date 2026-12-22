import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/search_button.dart';
import 'package:dijital_dunyam/features/birthdays/presentation/people_providers.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/diagrams_providers.dart';
import 'package:dijital_dunyam/features/lists/presentation/lists_providers.dart';
import 'package:dijital_dunyam/features/notes/presentation/notes_providers.dart';
import 'package:dijital_dunyam/features/projects/data/projects_providers.dart';
import 'package:dijital_dunyam/features/tables/presentation/tables_providers.dart';
import 'package:dijital_dunyam/features/tasks/presentation/tasks_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Library hub: one card per collection-type module.
class LibraryPage extends ConsumerWidget {
  const new({super.key});

  static ValueKey<String> cardKey(String id) => ValueKey('libraryCard.$id');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final colors = context.colors;
    final noteCount = ref.watch(noteCountProvider).value;
    final listCount = ref.watch(collectionSummariesProvider).value?.length;
    final peopleCount = ref.watch(peopleProvider).value?.length;
    final tableCount = ref.watch(gridsProvider).value?.length;
    final taskCount = ref.watch(openTasksProvider).value?.length;
    final diagramCount = ref.watch(diagramsProvider).value?.length;
    final projectCount = ref.watch(projectsProvider).value?.length ?? 0;

    final cards = [
      _HubCard(
        key: cardKey('projects'),
        icon: Icons.workspaces_outline,
        title: l10n.projectsTitle,
        subtitle: l10n.projectsCount(projectCount),
        accent: context.colorScheme.primary,
        onTap: () => context.go(AppRoutes.projects),
      ),
      _HubCard(
        key: cardKey('tasks'),
        icon: Icons.task_alt,
        title: l10n.libraryTasksTitle,
        subtitle: taskCount == null ? '' : l10n.libraryTasksCount(taskCount),
        accent: colors.tasks,
        onTap: () => context.go(AppRoutes.tasks),
      ),
      _HubCard(
        key: cardKey('notes'),
        icon: Icons.sticky_note_2_outlined,
        title: l10n.libraryNotesTitle,
        subtitle: noteCount == null ? '' : l10n.libraryNotesCount(noteCount),
        accent: colors.notes,
        onTap: () => context.go(AppRoutes.notes),
      ),
      _HubCard(
        key: cardKey('lists'),
        icon: Icons.collections_bookmark_outlined,
        title: l10n.libraryListsTitle,
        subtitle: listCount == null ? '' : l10n.libraryListsCount(listCount),
        accent: colors.lists,
        onTap: () => context.go(AppRoutes.lists),
      ),
      _HubCard(
        key: cardKey('tables'),
        icon: Icons.table_chart_outlined,
        title: l10n.libraryTablesTitle,
        subtitle: tableCount == null ? '' : l10n.libraryTablesCount(tableCount),
        accent: colors.tables,
        onTap: () => context.go(AppRoutes.tables),
      ),
      _HubCard(
        key: cardKey('diagrams'),
        icon: Icons.account_tree_outlined,
        title: l10n.libraryDiagramsTitle,
        subtitle: diagramCount == null
            ? ''
            : l10n.libraryDiagramsCount(diagramCount),
        accent: colors.diagrams,
        onTap: () => context.go(AppRoutes.diagrams),
      ),
      _HubCard(
        key: cardKey('people'),
        icon: Icons.cake_outlined,
        title: l10n.libraryPeopleTitle,
        subtitle: peopleCount == null
            ? ''
            : l10n.libraryPeopleCount(peopleCount),
        accent: colors.birthdays,
        onTap: () => context.go(AppRoutes.people),
      ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navLibrary),
        actions: [
          const SearchButton(),
          IconButton(
            tooltip: l10n.settingsTitle,
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => context.push(AppRoutes.settings),
          ),
        ],
      ),
      body: Scrollbar(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth - 2 * AppSpacing.lg;
            final columns =
                ((width + AppSpacing.md) /
                        (AppSizes.hubCardMinWidth + AppSpacing.md))
                    .floor()
                    .clamp(1, cards.length);
            final cardWidth = (width - (columns - 1) * AppSpacing.md) / columns;
            return SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Wrap(
                spacing: AppSpacing.md,
                runSpacing: AppSpacing.md,
                children: [
                  for (final card in cards)
                    SizedBox(width: cardWidth, child: card),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _HubCard extends StatelessWidget {
  const new({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.accent,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final Color accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.lg),
          child: Row(
            children: [
              CircleAvatar(
                radius: AppSizes.minTapTarget / 2,
                backgroundColor: accent.withValues(alpha: 0.15),
                foregroundColor: accent,
                child: Icon(icon, size: AppSizes.iconLg),
              ),
              const SizedBox(width: AppSpacing.lg),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: context.textTheme.titleMedium),
                    if (subtitle.isNotEmpty) ...[
                      const SizedBox(height: AppSpacing.xs),
                      Text(
                        subtitle,
                        style: context.textTheme.bodyMedium?.copyWith(
                          color: context.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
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
