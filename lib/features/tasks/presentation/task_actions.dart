import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/widgets/undo_snack_bar.dart';
import 'package:dijital_dunyam/features/tasks/domain/task.dart';
import 'package:dijital_dunyam/features/tasks/domain/task_repository.dart';
import 'package:material_ui/material_ui.dart';

/// Ticks [task] off (a repeating one moves to its next date) or opens a
/// completed one again, with an undo snackbar for ticking off.
Future<void> toggleTaskWithUndo(
  BuildContext context, {
  required TaskRepository repository,
  required Task task,
}) async {
  if (task.completedAt != null) {
    await repository.reopenTask(task.id);
    return;
  }
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  final before = await repository.completeTask(task.id);
  if (before == null) return;
  final after = await repository.getTask(task.id);
  final moved = after != null && after.completedAt == null;
  showUndoSnackBar(
    messenger,
    message: moved
        ? l10n.taskMovedToNext(
            DateTime(
              after.dueDate!.year,
              after.dueDate!.month,
              after.dueDate!.day,
            ),
          )
        : l10n.taskCompleted,
    undoLabel: l10n.undo,
    onUndo: () => unawaited(repository.updateTask(before)),
  );
}

/// Deletes [task] with an undo snackbar.
Future<void> deleteTaskWithUndo(
  BuildContext context, {
  required TaskRepository repository,
  required Task task,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  await repository.deleteTask(task.id);
  showUndoSnackBar(
    messenger,
    message: l10n.taskDeleted,
    undoLabel: l10n.undo,
    onUndo: () => unawaited(repository.restoreTask(task.id)),
  );
}
