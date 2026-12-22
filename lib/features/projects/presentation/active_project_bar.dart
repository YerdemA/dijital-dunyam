import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/projects/data/projects_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Wraps the tabs: while a shared project is open, a bar on top names it and
/// leads back to the personal space. Without it, personal records would seem
/// to have vanished. Also blocks quick add for readers ([canAdd]).
class ActiveProjectFrame extends ConsumerWidget {
  const new({required this.child, super.key});

  final Widget child;

  static const ValueKey<String> leaveKey = ValueKey('activeProjectLeave');

  /// Whether new records may be made here; tells a reader why not.
  static bool canAdd(BuildContext context) {
    final project = ProviderScope.containerOf(
      context,
      listen: false,
    ).read(activeProjectProvider).value;
    if (project == null || project.role.canEdit) return true;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(context.l10n.projectReadOnly)));
    return false;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final project = ref.watch(activeProjectProvider).value;
    final l10n = context.l10n;
    final scheme = context.colorScheme;
    return Column(
      children: [
        if (project != null)
          Material(
            color: scheme.secondaryContainer,
            child: SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  start: AppSpacing.lg,
                  end: AppSpacing.sm,
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.workspaces_outline,
                      size: AppSizes.iconSm,
                      color: scheme.onSecondaryContainer,
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: InkWell(
                        onTap: () => context.go(AppRoutes.project(project.id)),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            minHeight: AppSizes.minTapTarget,
                          ),
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Text(
                              project.role.canEdit
                                  ? project.name
                                  : l10n.projectBarReadOnly(project.name),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: context.textTheme.titleSmall?.copyWith(
                                color: scheme.onSecondaryContainer,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    TextButton(
                      key: leaveKey,
                      onPressed: () => ref
                          .read(projectsRepositoryProvider)
                          .setActiveProject(null),
                      child: Text(l10n.projectBarLeave),
                    ),
                  ],
                ),
              ),
            ),
          ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: project != null,
            child: child,
          ),
        ),
      ],
    );
  }
}
