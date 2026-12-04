import 'package:dijital_dunyam/features/calendar/presentation/calendar_view.dart';
import 'package:dijital_dunyam/features/tasks/data/tasks_providers.dart';
import 'package:dijital_dunyam/features/tasks/domain/task.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'tasks_providers.g.dart';

/// Open tasks in list order.
@riverpod
Stream<List<Task>> openTasks(Ref ref) =>
    ref.watch(taskRepositoryProvider).watchOpenTasks();

/// Recently completed tasks, newest first.
@riverpod
Stream<List<Task>> completedTasks(Ref ref) =>
    ref.watch(taskRepositoryProvider).watchCompletedTasks();

/// Tasks due on the 42 grid days of [month], by due date.
@riverpod
Stream<Map<DateTime, List<Task>>> monthTasks(Ref ref, DateTime month) {
  final days = CalendarView.gridDays(month);
  return ref
      .watch(taskRepositoryProvider)
      .watchTasksDueBetween(days.first, days.last)
      .map((tasks) {
        final result = <DateTime, List<Task>>{};
        for (final t in tasks) {
          result.putIfAbsent(t.dueDate!, () => []).add(t);
        }
        return result;
      });
}
