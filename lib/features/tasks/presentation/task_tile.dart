import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/tasks/data/tasks_providers.dart';
import 'package:dijital_dunyam/features/tasks/domain/task.dart';
import 'package:dijital_dunyam/features/tasks/presentation/task_actions.dart';
import 'package:dijital_dunyam/features/tasks/presentation/task_labels.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// One task: a round check button (ring in the priority color), the title
/// and its due date. Tap opens the form; right-click / long-press offers
/// delete. Used on the tasks page, Today and the calendar agenda.
class TaskTile extends ConsumerWidget {
  const new({
    required this.task,
    required this.today,
    this.showDue = true,
    super.key,
  });

  static ValueKey<String> keyOf(String id) => ValueKey('task.$id');
  static ValueKey<String> checkKey(String id) => ValueKey('task.check.$id');

  final Task task;

  /// Floating date of today (for "Bugün" / overdue).
  final DateTime today;

  /// The calendar agenda already shows the day.
  final bool showDue;

  Future<void> _menu(
    BuildContext context,
    WidgetRef ref,
    Offset position,
  ) async {
    final l10n = context.l10n;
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
            title: Text(l10n.taskDelete),
          ),
        ),
      ],
    );
    if (delete != true || !context.mounted) return;
    await deleteTaskWithUndo(
      context,
      repository: ref.read(taskRepositoryProvider),
      task: task,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final scheme = context.colorScheme;
    final done = task.completedAt != null;
    final overdue = TaskSchedule.isOverdue(task, today);
    final due = showDue ? TaskLabels.due(l10n, task, today) : null;
    final time = !showDue && task.dueMinute != null
        ? TaskLabels.time(l10n, task.dueMinute!)
        : null;
    final subtitle = due ?? time;
    final ring = TaskLabels.priorityColor(context, task.priority);

    return GestureDetector(
      onSecondaryTapDown: (d) => _menu(context, ref, d.globalPosition),
      onLongPressStart: (d) => _menu(context, ref, d.globalPosition),
      child: ListTile(
        key: keyOf(task.id),
        contentPadding: const EdgeInsets.only(right: AppSpacing.lg),
        leading: IconButton(
          key: checkKey(task.id),
          tooltip: done ? l10n.taskMarkOpen : l10n.taskMarkDone,
          onPressed: () => unawaited(
            toggleTaskWithUndo(
              context,
              repository: ref.read(taskRepositoryProvider),
              task: task,
            ),
          ),
          icon: AnimatedSwitcher(
            duration: AppMotion.fast,
            child: Icon(
              done ? Icons.check_circle : Icons.radio_button_unchecked,
              key: ValueKey(done),
              color: done ? context.colors.tasks : ring,
            ),
          ),
        ),
        minLeadingWidth: AppSizes.minTapTarget,
        title: Text(
          task.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: done
              ? TextStyle(
                  decoration: TextDecoration.lineThrough,
                  color: scheme.onSurfaceVariant,
                )
              : null,
        ),
        subtitle: subtitle == null && task.rrule == null
            ? null
            : Row(
                spacing: AppSpacing.xs,
                children: [
                  if (subtitle != null)
                    Flexible(
                      child: Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: overdue
                              ? scheme.error
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  if (task.rrule != null)
                    Icon(
                      Icons.repeat,
                      size: AppSizes.iconSm,
                      color: scheme.onSurfaceVariant,
                    ),
                  if (task.reminderMinutes.isNotEmpty && !done)
                    Icon(
                      Icons.notifications_outlined,
                      size: AppSizes.iconSm,
                      color: scheme.onSurfaceVariant,
                    ),
                ],
              ),
        onTap: () => GoRouter.of(context).push(AppRoutes.task(task.id)),
      ),
    );
  }
}
