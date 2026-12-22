import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/search_filter.dart';
import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/reminders/data/source_reminders.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder.dart';
import 'package:dijital_dunyam/core/utils/search_text.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/calendar/domain/event_recurrence.dart';
import 'package:dijital_dunyam/features/tasks/domain/task.dart';
import 'package:dijital_dunyam/features/tasks/domain/task_repository.dart';
import 'package:drift/drift.dart';

/// [TaskRepository] on Drift.
class DriftTaskRepository implements TaskRepository {
  new(this._db, {this.everyProject = false})
    : _reminders = SourceReminders(_db, ReminderSourceType.task);

  final AppDatabase _db;

  /// Notifications work on everything the device holds, whichever project
  /// (or the personal space) is open.
  final bool everyProject;

  Expression<bool> _inScope(Expression<String> projectId) =>
      everyProject ? const Constant(true) : _db.inActiveProject(projectId);
  final SourceReminders _reminders;

  $TasksTable get _tasks => _db.tasks;

  static const int _dayMinutes = 24 * 60;

  SimpleSelectStatement<$TasksTable, TaskRow> _open() => _db.select(_tasks)
    ..where(
      (t) =>
          t.deletedAt.isNull() & t.completedAt.isNull() & _inScope(t.projectId),
    )
    ..orderBy([
      (t) => OrderingTerm(expression: t.dueDate, nulls: NullsOrder.last),
      (t) => OrderingTerm(expression: t.dueMinute, nulls: NullsOrder.first),
      (t) => OrderingTerm.asc(t.createdAt),
      (t) => OrderingTerm.asc(t.id),
    ]);

  SimpleSelectStatement<$TasksTable, TaskRow> _byId(String id) =>
      _db.select(_tasks)..where(
        (t) => t.id.equals(id) & t.deletedAt.isNull() & _inScope(t.projectId),
      );

  @override
  Stream<List<Task>> watchOpenTasks() =>
      _open().watch().asyncMap(_toTasks).map(_byPriority);

  @override
  Future<List<Task>> getOpenTasks() async =>
      _byPriority(await _toTasks(await _open().get()));

  /// Within the same due date and time, higher priority first (stable).
  static List<Task> _byPriority(List<Task> tasks) {
    final indexed = tasks.indexed.toList()
      ..sort((a, b) {
        final (ia, x) = a;
        final (ib, y) = b;
        if (x.dueDate == y.dueDate && x.dueMinute == y.dueMinute) {
          final byPriority = y.priority.index.compareTo(x.priority.index);
          if (byPriority != 0) return byPriority;
        }
        return ia.compareTo(ib);
      });
    return [for (final (_, t) in indexed) t];
  }

  @override
  Stream<List<Task>> watchCompletedTasks({int limit = 50}) =>
      (_db.select(_tasks)
            ..where(
              (t) =>
                  t.deletedAt.isNull() &
                  t.completedAt.isNotNull() &
                  _inScope(t.projectId),
            )
            ..orderBy([
              (t) => OrderingTerm.desc(t.completedAt),
              (t) => OrderingTerm.asc(t.id),
            ])
            ..limit(limit))
          .watch()
          .asyncMap(_toTasks);

  @override
  Stream<List<Task>> watchTasksDueBetween(DateTime from, DateTime to) =>
      (_db.select(_tasks)
            ..where(
              (t) =>
                  t.deletedAt.isNull() &
                  _inScope(t.projectId) &
                  t.dueDate.isBiggerOrEqualValue(from) &
                  t.dueDate.isSmallerOrEqualValue(to),
            )
            ..orderBy([
              (t) => OrderingTerm.asc(t.dueDate),
              (t) => OrderingTerm(
                expression: t.dueMinute,
                nulls: NullsOrder.first,
              ),
              (t) => OrderingTerm.asc(t.createdAt),
            ]))
          .watch()
          .asyncMap(_toTasks);

  @override
  Stream<List<Task>> searchTasks(String query) {
    final where = searchFilter(_tasks.searchText, query);
    if (where == null) return Stream.value(const []);
    return (_db.select(_tasks)
          ..where((t) => t.deletedAt.isNull() & _inScope(t.projectId) & where)
          ..orderBy([
            (t) => OrderingTerm(
              expression: t.completedAt,
              nulls: NullsOrder.first,
            ),
            (t) => OrderingTerm.desc(t.updatedAt),
          ]))
        .watch()
        .asyncMap(_toTasks);
  }

  @override
  Stream<Task?> watchTask(String id) => _byId(id).watchSingleOrNull().asyncMap(
    (row) async => row == null ? null : (await _toTasks([row])).single,
  );

  @override
  Future<Task?> getTask(String id) async {
    final row = await _byId(id).getSingleOrNull();
    return row == null ? null : (await _toTasks([row])).single;
  }

  @override
  Future<Task> createTask({
    required String title,
    String? note,
    DateTime? dueDate,
    int? dueMinute,
    TaskPriority priority = TaskPriority.none,
    String? rrule,
    List<int> reminderMinutes = const [],
  }) {
    final trimmed = _validate(title, dueDate, dueMinute, rrule);
    final minutes = dueDate == null
        ? const <int>[]
        : SourceReminders.normalize(reminderMinutes);
    final now = nowUtc();
    return _db.transaction(() async {
      final row = await _db
          .into(_tasks)
          .insertReturning(
            TasksCompanion.insert(
              title: trimmed,
              note: Value(_blankToNull(note)),
              dueDate: Value(dueDate),
              dueMinute: Value(dueMinute),
              priority: Value(priority),
              rrule: Value(rrule),
              searchText: Value(SearchText.of([trimmed, note])),
              createdAt: Value(now),
              updatedAt: Value(now),
            ),
          );
      await _reminders.replace(row.id, minutes);
      return _toTask(row, minutes);
    });
  }

  @override
  Future<void> updateTask(Task task) {
    final trimmed = _validate(
      task.title,
      task.dueDate,
      task.dueMinute,
      task.rrule,
    );
    final minutes = task.dueDate == null
        ? const <int>[]
        : SourceReminders.normalize(task.reminderMinutes);
    return _db.transaction(() async {
      await (_db.update(_tasks)..where((t) => t.id.equals(task.id))).write(
        TasksCompanion(
          title: Value(trimmed),
          note: Value(_blankToNull(task.note)),
          dueDate: Value(task.dueDate),
          dueMinute: Value(task.dueMinute),
          priority: Value(task.priority),
          rrule: Value(task.rrule),
          completedAt: Value(task.completedAt?.toUtc()),
          searchText: Value(SearchText.of([trimmed, task.note])),
          updatedAt: Value(nowUtc()),
          isDirty: const Value(true),
        ),
      );
      await _reminders.replace(task.id, minutes);
    });
  }

  @override
  Future<Task?> completeTask(String id) => _db.transaction(() async {
    final before = await getTask(id);
    if (before == null || before.completedAt != null) return before;
    final next = TaskSchedule.advance(before);
    await (_db.update(_tasks)..where((t) => t.id.equals(id))).write(
      next != null
          ? TasksCompanion(
              dueDate: Value(next.dueDate),
              rrule: Value(next.rrule),
              updatedAt: Value(nowUtc()),
              isDirty: const Value(true),
            )
          : TasksCompanion(
              completedAt: Value(nowUtc()),
              updatedAt: Value(nowUtc()),
              isDirty: const Value(true),
            ),
    );
    return before;
  });

  @override
  Future<void> reopenTask(String id) async {
    await (_db.update(_tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        completedAt: const Value(null),
        updatedAt: Value(nowUtc()),
        isDirty: const Value(true),
      ),
    );
  }

  @override
  Future<void> deleteTask(String id) => _setDeleted(id, nowUtc());

  @override
  Future<void> restoreTask(String id) => _setDeleted(id, null);

  Future<void> _setDeleted(String id, DateTime? deletedAt) async {
    await (_db.update(_tasks)..where((t) => t.id.equals(id))).write(
      TasksCompanion(
        deletedAt: Value(deletedAt),
        updatedAt: Value(nowUtc()),
        isDirty: const Value(true),
      ),
    );
  }

  // ------------------------------------------------------------- mapping

  static String _validate(
    String title,
    DateTime? dueDate,
    int? dueMinute,
    String? rrule,
  ) {
    final trimmed = title.trim();
    if (trimmed.isEmpty) throw ArgumentError.value(title, 'title', 'blank');
    if (dueDate != null && !EventTimes.isFloatingDate(dueDate)) {
      throw ArgumentError.value(dueDate, 'dueDate', 'not a floating date');
    }
    if (dueMinute != null &&
        (dueDate == null || dueMinute < 0 || dueMinute >= _dayMinutes)) {
      throw ArgumentError.value(dueMinute, 'dueMinute');
    }
    if (rrule != null && (dueDate == null || !EventRecurrence.isValid(rrule))) {
      throw ArgumentError.value(rrule, 'rrule');
    }
    return trimmed;
  }

  static String? _blankToNull(String? text) =>
      text == null || text.trim().isEmpty ? null : text;

  Future<List<Task>> _toTasks(List<TaskRow> rows) async {
    final minutes = await _reminders.minutesFor(rows.map((r) => r.id));
    return [for (final row in rows) _toTask(row, minutes[row.id] ?? const [])];
  }

  static Task _toTask(TaskRow row, List<int> minutes) => Task(
    id: row.id,
    title: row.title,
    note: row.note,
    dueDate: switch (row.dueDate?.toUtc()) {
      final d? => DateTime.utc(d.year, d.month, d.day),
      null => null,
    },
    dueMinute: row.dueMinute,
    priority: row.priority,
    rrule: row.rrule,
    completedAt: row.completedAt?.toUtc(),
    reminderMinutes: List.unmodifiable(minutes),
    createdAt: row.createdAt.toUtc(),
    updatedAt: row.updatedAt.toUtc(),
  );
}
