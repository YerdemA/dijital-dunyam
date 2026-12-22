import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/widgets/empty_state.dart';
import 'package:dijital_dunyam/features/projects/data/projects_providers.dart';
import 'package:dijital_dunyam/features/projects/data/projects_repository.dart';
import 'package:dijital_dunyam/features/projects/domain/project_cloud.dart';
import 'package:dijital_dunyam/features/projects/presentation/project_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Shared projects of this device, with "create" and "join with a code".
class ProjectsPage extends ConsumerStatefulWidget {
  const new({super.key});

  static const ValueKey<String> createKey = ValueKey('projectCreate');
  static const ValueKey<String> joinKey = ValueKey('projectJoin');

  @override
  ConsumerState<ProjectsPage> createState() => _ProjectsPageState();
}

class _ProjectsPageState extends ConsumerState<ProjectsPage> {
  @override
  void initState() {
    super.initState();
    // Projects joined on the account's other devices, changed roles.
    unawaited(
      ref.read(projectsRepositoryProvider).refresh().catchError((Object e) {
        debugPrint('Refreshing projects failed: $e');
      }),
    );
  }

  Future<void> _open(
    Future<ProjectAccess?> Function(BuildContext, ProjectsRepository) ask,
  ) async {
    final project = await ask(context, ref.read(projectsRepositoryProvider));
    if (project != null && mounted) context.go(AppRoutes.project(project.id));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final projects = ref.watch(projectsProvider);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.projectsTitle)),
      body: projects.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.projectGenericError)),
        data: (rows) => rows.isEmpty
            ? EmptyState(
                icon: Icons.workspaces_outline,
                message: l10n.projectsEmpty,
                actionLabel: l10n.projectCreate,
                actionKey: ProjectsPage.createKey,
                onAction: () => _open(showCreateProjectDialog),
                secondaryActionLabel: l10n.projectJoin,
                secondaryActionKey: ProjectsPage.joinKey,
                onSecondaryAction: () => _open(showJoinProjectDialog),
              )
            : ListView(
                padding: const EdgeInsets.all(AppSpacing.lg),
                children: [
                  Wrap(
                    spacing: AppSpacing.sm,
                    runSpacing: AppSpacing.sm,
                    children: [
                      FilledButton.icon(
                        key: ProjectsPage.createKey,
                        onPressed: () => _open(showCreateProjectDialog),
                        icon: const Icon(Icons.add),
                        label: Text(l10n.projectCreate),
                      ),
                      OutlinedButton.icon(
                        key: ProjectsPage.joinKey,
                        onPressed: () => _open(showJoinProjectDialog),
                        icon: const Icon(Icons.key_outlined),
                        label: Text(l10n.projectJoin),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  for (final project in rows)
                    Card(
                      clipBehavior: Clip.antiAlias,
                      child: ListTile(
                        leading: const Icon(Icons.workspaces_outline),
                        title: Text(project.name),
                        subtitle: Text(projectRoleLabel(l10n, project.role)),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => context.go(AppRoutes.project(project.id)),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}
