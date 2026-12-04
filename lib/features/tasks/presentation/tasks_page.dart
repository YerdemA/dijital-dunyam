import 'dart:async';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/empty_state.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/core/widgets/search_button.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_view.dart';
import 'package:dijital_dunyam/features/tasks/data/tasks_providers.dart';
import 'package:dijital_dunyam/features/tasks/domain/task.dart';
import 'package:dijital_dunyam/features/tasks/presentation/task_labels.dart';
import 'package:dijital_dunyam/features/tasks/presentation/task_tile.dart';
import 'package:dijital_dunyam/features/tasks/presentation/tasks_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

/// Open tasks grouped by due date (overdue, today, tomorrow, upcoming,
/// undated), a field to add one by typing, and the completed ones folded
/// at the end.
class TasksPage extends ConsumerStatefulWidget {
  const new({super.key});

  static const ValueKey<String> newTaskKey = ValueKey('tasks.new');
  static const ValueKey<String> quickAddKey = ValueKey('tasks.quickAdd');
  static const ValueKey<String> completedKey = ValueKey('tasks.completed');
  static ValueKey<String> groupKey(TaskGroup g) =>
      ValueKey('tasks.group.${g.name}');

  @override
  ConsumerState<TasksPage> createState() => _TasksPageState();
}

class _TasksPageState extends ConsumerState<TasksPage> {
  final TextEditingController _quick = TextEditingController();
  final FocusNode _quickFocus = FocusNode();

  @override
  void dispose() {
    _quick.dispose();
    _quickFocus.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    await GoRouter.of(context).push(AppRoutes.newTask());
  }

  /// Adds the typed task (undated) and keeps the field ready for the next.
  Future<void> _addTyped(String text) async {
    if (text.trim().isEmpty) return;
    _quick.clear();
    _quickFocus.requestFocus();
    await ref.read(taskRepositoryProvider).createTask(title: text);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final open = ref.watch(openTasksProvider);
    final completed = ref.watch(completedTasksProvider).value ?? const [];
    final today = CalendarView.dayOf(clock.now(), tz.local);

    final quickAdd = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: TextField(
        key: TasksPage.quickAddKey,
        controller: _quick,
        focusNode: _quickFocus,
        textCapitalization: TextCapitalization.sentences,
        textInputAction: TextInputAction.done,
        decoration: InputDecoration(
          hintText: l10n.taskQuickAddHint,
          prefixIcon: Icon(Icons.add_task, color: context.colors.tasks),
        ),
        onSubmitted: _addTyped,
      ),
    );

    final Widget body;
    switch (open) {
      case AsyncData(value: final list) when list.isEmpty && completed.isEmpty:
        body = Column(
          children: [
            _Constrained(child: quickAdd),
            Expanded(
              child: EmptyState(
                icon: Icons.task_alt,
                message: l10n.emptyTasksMessage,
                accentColor: context.colors.tasks,
                actionLabel: l10n.emptyAddFirst,
                onAction: _create,
              ),
            ),
          ],
        );
      case AsyncData(value: final list):
        final groups = <TaskGroup, List<Task>>{};
        for (final t in list) {
          groups.putIfAbsent(TaskGroup.of(t, today), () => []).add(t);
        }
        body = Scrollbar(
          child: ListView(
            padding: const EdgeInsets.only(bottom: AppSpacing.xxxl * 2),
            children: [
              _Constrained(child: quickAdd),
              for (final g in TaskGroup.values)
                if (groups[g] case final tasks?) ...[
                  _Constrained(
                    child: _GroupHeader(
                      key: TasksPage.groupKey(g),
                      title: TaskLabels.group(l10n, g),
                      count: tasks.length,
                      color: g == TaskGroup.overdue
                          ? context.colorScheme.error
                          : null,
                    ),
                  ),
                  for (final t in tasks)
                    _Constrained(
                      child: TaskTile(task: t, today: today),
                    ),
                ],
              if (completed.isNotEmpty)
                _Constrained(
                  child: ExpansionTile(
                    key: TasksPage.completedKey,
                    title: Text(
                      '${l10n.taskGroupCompleted} (${completed.length})',
                      style: context.textTheme.titleSmall,
                    ),
                    shape: const Border(),
                    collapsedShape: const Border(),
                    children: [
                      for (final t in completed)
                        TaskTile(task: t, today: today),
                    ],
                  ),
                ),
            ],
          ),
        );
      case AsyncError(:final error):
        body = Center(child: Text('$error'));
      case _:
        body = const SizedBox.shrink();
    }

    return PageShortcuts(
      onNew: _create,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.libraryTasksTitle),
          actions: [
            const SearchButton(),
            IconButton(
              key: TasksPage.newTaskKey,
              tooltip: l10n.newTask,
              icon: const Icon(Icons.add),
              onPressed: _create,
            ),
            const SizedBox(width: AppSpacing.sm),
          ],
        ),
        body: body,
      ),
    );
  }
}

class _Constrained extends StatelessWidget {
  const new({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppSizes.editorMaxWidth),
      child: child,
    ),
  );
}

class _GroupHeader extends StatelessWidget {
  const new({required this.title, required this.count, this.color, super.key});

  final String title;
  final int count;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.xs,
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: context.textTheme.titleSmall?.copyWith(color: color),
            ),
          ),
          Text(
            '$count',
            style: context.textTheme.labelMedium?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}
