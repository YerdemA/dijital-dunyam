import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/projects/data/projects_providers.dart';
import 'package:dijital_dunyam/features/projects/data/projects_repository.dart';
import 'package:dijital_dunyam/features/projects/domain/project_cloud.dart';
import 'package:dijital_dunyam/features/projects/presentation/project_dialog.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'project_detail_page.g.dart';

@riverpod
Stream<ProjectAccess?> project(Ref ref, String id) =>
    ref.watch(projectsRepositoryProvider).watchProject(id);

@riverpod
Stream<ProjectCodes?> projectCodes(Ref ref, String id) =>
    ref.watch(projectsRepositoryProvider).watchCodes(id);

/// Read again each time the page opens (and with its refresh button).
@riverpod
Future<List<ProjectChange>> projectActivity(Ref ref, String id) =>
    ref.watch(projectsRepositoryProvider).activity(id);

/// One shared project: its modules, codes (owner) and change log.
class ProjectDetailPage extends ConsumerWidget {
  const new({required this.projectId, super.key});

  final String projectId;

  static const ValueKey<String> openKey = ValueKey('projectOpen');

  /// From here on every module shows this project (see `ActiveProjectFrame`).
  Future<void> _open(BuildContext context, WidgetRef ref, String route) async {
    await ref.read(projectsRepositoryProvider).setActiveProject(projectId);
    if (context.mounted) context.go(route);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final project = ref.watch(projectProvider(projectId));
    return Scaffold(
      appBar: AppBar(title: Text(project.value?.name ?? l10n.projectsTitle)),
      body: project.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => Center(child: Text(l10n.projectGenericError)),
        data: (row) {
          if (row == null) return Center(child: Text(l10n.projectNotFound));
          final role = row.role;
          return ListView(
            padding: const EdgeInsets.all(AppSpacing.lg),
            children: [
              Text(
                projectRoleLabel(l10n, role),
                style: context.textTheme.titleMedium,
              ),
              if (!role.canEdit) ...[
                const SizedBox(height: AppSpacing.xs),
                Text(l10n.projectReadOnly),
              ],
              const SizedBox(height: AppSpacing.md),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.icon(
                  key: openKey,
                  onPressed: () => _open(context, ref, AppRoutes.library),
                  icon: const Icon(Icons.workspaces_outline),
                  label: Text(l10n.projectOpen),
                ),
              ),
              if (role == ProjectRole.owner) ...[
                const SizedBox(height: AppSpacing.lg),
                _Codes(projectId: projectId),
              ],
              const SizedBox(height: AppSpacing.lg),
              for (final (icon, title, path) in [
                (
                  Icons.sticky_note_2_outlined,
                  l10n.libraryNotesTitle,
                  AppRoutes.notes,
                ),
                (Icons.task_alt, l10n.libraryTasksTitle, AppRoutes.tasks),
                (
                  Icons.collections_bookmark_outlined,
                  l10n.libraryListsTitle,
                  AppRoutes.lists,
                ),
                (
                  Icons.calendar_month_outlined,
                  l10n.navCalendar,
                  AppRoutes.calendar,
                ),
                (
                  Icons.cake_outlined,
                  l10n.libraryPeopleTitle,
                  AppRoutes.people,
                ),
                (
                  Icons.check_circle_outline,
                  l10n.navRoutines,
                  AppRoutes.routines,
                ),
                (
                  Icons.table_chart_outlined,
                  l10n.libraryTablesTitle,
                  AppRoutes.tables,
                ),
                (
                  Icons.account_tree_outlined,
                  l10n.libraryDiagramsTitle,
                  AppRoutes.diagrams,
                ),
              ])
                Card(
                  clipBehavior: Clip.antiAlias,
                  child: ListTile(
                    leading: Icon(icon),
                    title: Text(title),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => _open(context, ref, path),
                  ),
                ),
              const SizedBox(height: AppSpacing.lg),
              _Activity(projectId: projectId),
            ],
          );
        },
      ),
    );
  }
}

/// The owner's join codes: copy, renew.
class _Codes extends ConsumerWidget {
  const new({required this.projectId});

  final String projectId;

  Future<void> _renew(
    BuildContext context,
    WidgetRef ref,
    Future<void> Function(ProjectsRepository projects) renew,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    String message;
    try {
      await renew(ref.read(projectsRepositoryProvider));
      message = l10n.projectCodeRenewed;
    } on ProjectException catch (e) {
      debugPrint('Renewing a project code failed: $e');
      message = projectFailureText(l10n, e.failure);
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final stored = ref.watch(projectCodesProvider(projectId));
    if (!stored.hasValue) return const SizedBox.shrink();
    final codes = stored.value;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          codes == null ? l10n.projectCodesElsewhere : l10n.projectShareCreated,
        ),
        const SizedBox(height: AppSpacing.sm),
        if (codes == null)
          OutlinedButton.icon(
            onPressed: () =>
                _renew(context, ref, (p) => p.renewAllCodes(projectId)),
            icon: const Icon(Icons.refresh),
            label: Text(l10n.projectNewCodes),
          )
        else
          for (final (label, code, role) in [
            (l10n.projectReaderCode, codes.reader, ProjectRole.reader),
            (l10n.projectEditorCode, codes.editor, ProjectRole.editor),
          ])
            _CodeTile(
              label: label,
              code: code,
              onRenew: () =>
                  _renew(context, ref, (p) => p.renewCode(projectId, role)),
            ),
      ],
    );
  }
}

class _CodeTile extends StatelessWidget {
  const new({required this.label, required this.code, required this.onRenew});

  final String label;
  final String code;
  final VoidCallback onRenew;

  @override
  Widget build(BuildContext context) => Card(
    child: ListTile(
      title: Text(label),
      subtitle: SelectableText(code),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: context.l10n.projectCopy,
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final copied = context.l10n.projectCopied;
              await Clipboard.setData(ClipboardData(text: code));
              messenger
                ..hideCurrentSnackBar()
                ..showSnackBar(SnackBar(content: Text(copied)));
            },
            icon: const Icon(Icons.copy),
          ),
          IconButton(
            tooltip: context.l10n.projectRotateCode,
            onPressed: onRenew,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
    ),
  );
}

class _Activity extends ConsumerWidget {
  const new({required this.projectId});

  final String projectId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final activity = ref.watch(projectActivityProvider(projectId));
    final time = DateFormat.yMMMd(l10n.localeName).add_Hm();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                l10n.projectActivity,
                style: context.textTheme.titleMedium,
              ),
            ),
            IconButton(
              tooltip: l10n.projectActivityRefresh,
              onPressed: () =>
                  ref.invalidate(projectActivityProvider(projectId)),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        switch (activity) {
          AsyncValue(value: final rows?) when rows.isEmpty => Text(
            l10n.projectActivityEmpty,
          ),
          AsyncValue(value: final rows?) => Column(
            children: [
              for (final change in rows)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(switch (change.action) {
                    ProjectAction.created => Icons.add_circle_outline,
                    ProjectAction.updated => Icons.edit_outlined,
                    ProjectAction.deleted => Icons.delete_outline,
                  }),
                  title: Text(_title(l10n, change)),
                  subtitle: Text(_details(l10n, change, time)),
                ),
            ],
          ),
          AsyncValue(hasError: true) => Text(l10n.projectActivityFailed),
          _ => const LinearProgressIndicator(),
        },
      ],
    );
  }

  static String _title(AppLocalizations l10n, ProjectChange change) {
    final actor = change.actor.isEmpty ? l10n.projectParticipant : change.actor;
    final component = l10n.projectComponent(change.component);
    return l10n.projectActivityRow(actor, switch (change.action) {
      ProjectAction.created => l10n.projectActionCreated,
      ProjectAction.updated => l10n.projectActionUpdated,
      ProjectAction.deleted => l10n.projectActionDeleted,
    }, change.label.isEmpty ? component : '$component · ${change.label}');
  }

  static String _details(
    AppLocalizations l10n,
    ProjectChange change,
    DateFormat time,
  ) {
    final at = time.format(change.at.toLocal());
    // Technical columns have no name for people (empty): left out.
    final fields = {
      for (final f in change.fields)
        // `date` is a keyword in ICU messages.
        l10n.projectField(f == 'date' ? 'due_date' : f),
    }..remove('');
    return fields.isEmpty
        ? at
        : '$at\n${l10n.projectChangedFields(fields.join(', '))}';
  }
}
