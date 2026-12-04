import 'package:dijital_dunyam/features/tasks/domain/task.dart';

/// To-do tasks. Results are filtered `deletedAt IS NULL` and carry their
/// [Task.reminderMinutes] (stored in the shared reminders table).
abstract interface class TaskRepository {
  /// Open tasks: by due date (undated last), time (untimed first), higher
  /// priority first, then oldest first.
  Stream<List<Task>> watchOpenTasks();

  Future<List<Task>> getOpenTasks();

  /// Completed tasks, most recently completed first.
  Stream<List<Task>> watchCompletedTasks({int limit = 50});

  /// Tasks (open and completed) due on a date in `[from, to]` (floating
  /// dates, inclusive).
  Stream<List<Task>> watchTasksDueBetween(DateTime from, DateTime to);

  /// Tasks whose title or note matches every term of [query]; empty for a
  /// blank query.
  Stream<List<Task>> searchTasks(String query);

  Stream<Task?> watchTask(String id);

  Future<Task?> getTask(String id);

  /// Throws [ArgumentError] for a blank title, a [dueDate] that is not a
  /// floating date, a [dueMinute] outside the day or without a date, an
  /// invalid [rrule] or one without a date, or a bad reminder. Reminders of
  /// an undated task are dropped.
  Future<Task> createTask({
    required String title,
    String? note,
    DateTime? dueDate,
    int? dueMinute,
    TaskPriority priority = TaskPriority.none,
    String? rrule,
    List<int> reminderMinutes = const [],
  });

  /// Saves every field of [task] (same checks as [createTask]).
  Future<void> updateTask(Task task);

  /// Ticks [id] off: a repeating task moves to its next date (completed
  /// when the rule has ended), others get `completedAt`. Returns the task
  /// as it was (for undo with [updateTask]); `null` when not found.
  Future<Task?> completeTask(String id);

  /// Opens a completed task again.
  Future<void> reopenTask(String id);

  Future<void> deleteTask(String id);

  Future<void> restoreTask(String id);
}
