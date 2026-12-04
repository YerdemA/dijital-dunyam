import 'dart:async';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/features/calendar/domain/recurrence_spec.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_view.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_form_page.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_labels.dart';
import 'package:dijital_dunyam/features/calendar/presentation/recurrence_sheet.dart';
import 'package:dijital_dunyam/features/settings/presentation/first_reminder_prompt.dart';
import 'package:dijital_dunyam/features/tasks/data/tasks_providers.dart';
import 'package:dijital_dunyam/features/tasks/domain/task.dart';
import 'package:dijital_dunyam/features/tasks/domain/task_repository.dart';
import 'package:dijital_dunyam/features/tasks/presentation/task_actions.dart';
import 'package:dijital_dunyam/features/tasks/presentation/task_labels.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

/// Create / edit a task. Leaving with a title saves (like the other forms).
/// Time, repeat and reminders need a due date and appear once it is set.
class TaskFormPage extends ConsumerStatefulWidget {
  /// [taskId] `null` = new task, due on [initialDay] when given.
  const new({required this.taskId, this.initialDay, super.key});

  final String? taskId;
  final DateTime? initialDay;

  static const ValueKey<String> titleKey = ValueKey('taskForm.title');
  static const ValueKey<String> noteKey = ValueKey('taskForm.note');
  static const ValueKey<String> dueKey = ValueKey('taskForm.due');
  static const ValueKey<String> clearDueKey = ValueKey('taskForm.clearDue');
  static const ValueKey<String> timeKey = ValueKey('taskForm.time');
  static const ValueKey<String> clearTimeKey = ValueKey('taskForm.clearTime');
  static const ValueKey<String> repeatKey = ValueKey('taskForm.repeat');
  static const ValueKey<String> addReminderKey = ValueKey('taskForm.addRem');
  static const ValueKey<String> saveKey = ValueKey('taskForm.save');
  static const ValueKey<String> menuKey = ValueKey('taskForm.menu');
  static const ValueKey<String> deleteKey = ValueKey('taskForm.delete');
  static ValueKey<String> priorityKey(TaskPriority p) =>
      ValueKey('taskForm.priority.${p.name}');
  static ValueKey<String> reminderKey(int minutes) =>
      ValueKey('taskForm.reminder.$minutes');
  static ValueKey<String> reminderOptionKey(int minutes) =>
      ValueKey('taskForm.reminderOption.$minutes');

  @override
  ConsumerState<TaskFormPage> createState() => _TaskFormPageState();
}

class _TaskFormPageState extends ConsumerState<TaskFormPage> {
  late final TaskRepository _repo;

  Task? _original;
  bool _loaded = false;
  bool _missing = false;
  bool _closing = false;
  bool _showTitleError = false;

  final _title = TextEditingController();
  final _note = TextEditingController();
  DateTime? _due;
  int? _minute;
  TaskPriority _priority = TaskPriority.none;
  String? _rrule;
  List<int> _reminders = const [];

  @override
  void initState() {
    super.initState();
    _repo = ref.read(taskRepositoryProvider);
    _due = widget.initialDay;
    if (widget.taskId == null) {
      _loaded = true;
    } else {
      unawaited(_load(widget.taskId!));
    }
  }

  Future<void> _load(String id) async {
    final task = await _repo.getTask(id);
    if (!mounted) return;
    setState(() {
      _loaded = true;
      _missing = task == null;
      _original = task;
      if (task == null) return;
      _title.text = task.title;
      _note.text = task.note ?? '';
      _due = task.dueDate;
      _minute = task.dueMinute;
      _priority = task.priority;
      _rrule = task.rrule;
      _reminders = task.reminderMinutes;
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  static String? _orNull(String text) => text.trim().isEmpty ? null : text;

  /// Saves when there is something valid to save; returns whether the form
  /// may close.
  Future<bool> _save({required bool explicit}) async {
    final title = _title.text.trim();
    if (title.isEmpty) {
      if (explicit) {
        setState(() => _showTitleError = true);
        return false;
      }
      return true; // Leaving without a title discards the changes.
    }
    final original = _original;
    if (original == null) {
      await _repo.createTask(
        title: title,
        note: _orNull(_note.text),
        dueDate: _due,
        dueMinute: _minute,
        priority: _priority,
        rrule: _rrule,
        reminderMinutes: _reminders,
      );
      return true;
    }
    final edited = original.copyWith(
      title: title,
      note: _orNull(_note.text),
      dueDate: _due,
      dueMinute: _minute,
      priority: _priority,
      rrule: _rrule,
      reminderMinutes: _reminders,
    );
    if (edited != original) await _repo.updateTask(edited);
    return true;
  }

  Future<void> _close({required bool explicit}) async {
    if (_closing) return;
    _closing = true;
    final navigator = Navigator.of(context);
    final remind =
        !_missing && _title.text.trim().isNotEmpty && _reminders.isNotEmpty;
    final canClose = _missing || await _save(explicit: explicit);
    if (!canClose) {
      _closing = false;
      return;
    }
    if (remind && mounted) {
      await askNotificationsAfterFirstReminder(context, ref);
    }
    if (mounted) navigator.pop();
  }

  Future<void> _delete() async {
    final original = _original;
    if (original == null) return;
    final navigator = Navigator.of(context);
    await deleteTaskWithUndo(context, repository: _repo, task: original);
    if (!mounted) return;
    _closing = true;
    navigator.pop();
  }

  // --- Editing -----------------------------------------------------------

  Future<void> _editDue() async {
    final current = _due ?? CalendarView.dayOf(clock.now(), tz.local);
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(current.year, current.month, current.day),
      firstDate: DateTime(current.year - 100),
      lastDate: DateTime(current.year + 100),
    );
    if (picked == null) return;
    setState(() => _due = DateTime.utc(picked.year, picked.month, picked.day));
  }

  void _clearDue() => setState(() {
    _due = null;
    _minute = null;
    _rrule = null;
    _reminders = const [];
  });

  Future<void> _editTime() async {
    final minute = _minute ?? EventFormPage.defaultTaskMinute;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
    );
    if (picked == null) return;
    setState(() => _minute = picked.hour * 60 + picked.minute);
  }

  Future<void> _editRecurrence() async {
    final rrule = _rrule;
    final result = await showRecurrenceSheet(
      context,
      current: rrule == null ? null : RecurrenceSpec.tryParse(rrule),
      start: _due!,
    );
    if (result == null) return;
    setState(() => _rrule = result.spec?.toRrule());
  }

  List<int> get _offered => _minute == null
      ? EventFormPage.allDayReminders
      : EventFormPage.timedReminders;

  Future<void> _addReminder() async {
    final l10n = context.l10n;
    final allDay = _minute == null;
    final offered = _offered.where((m) => !_reminders.contains(m)).toList();
    final picked = await showModalBottomSheet<int>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) => ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
        children: [
          for (final minutes in offered)
            ListTile(
              key: TaskFormPage.reminderOptionKey(minutes),
              leading: const Icon(Icons.notifications_outlined),
              title: Text(EventLabels.reminder(l10n, minutes, allDay: allDay)),
              onTap: () => Navigator.of(context).pop(minutes),
            ),
        ],
      ),
    );
    if (picked == null) return;
    setState(() => _reminders = [..._reminders, picked]..sort());
  }

  // --- Build -------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!_loaded || _missing) {
      return Scaffold(
        appBar: AppBar(),
        body: _missing
            ? Center(child: Text(l10n.taskNotFound))
            : const SizedBox.shrink(),
      );
    }
    final due = _due;
    final minute = _minute;

    final fields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.lg,
      children: [
        TextField(
          key: TaskFormPage.titleKey,
          controller: _title,
          autofocus: widget.taskId == null,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: l10n.taskTitleLabel,
            errorText: _showTitleError ? l10n.taskTitleRequired : null,
          ),
          onChanged: (_) {
            if (_showTitleError) setState(() => _showTitleError = false);
          },
        ),
        _Section(
          label: l10n.taskDue,
          child: Row(
            spacing: AppSpacing.sm,
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: TaskFormPage.dueKey,
                  onPressed: _editDue,
                  icon: const Icon(Icons.event_outlined),
                  label: Text(
                    due == null ? l10n.taskAddDue : EventLabels.date(l10n, due),
                  ),
                ),
              ),
              if (due != null)
                OutlinedButton.icon(
                  key: TaskFormPage.timeKey,
                  onPressed: _editTime,
                  icon: const Icon(Icons.schedule),
                  label: Text(
                    minute == null
                        ? l10n.taskAddTime
                        : TaskLabels.time(l10n, minute),
                  ),
                ),
              if (minute != null)
                IconButton(
                  key: TaskFormPage.clearTimeKey,
                  tooltip: l10n.taskRemoveTime,
                  icon: const Icon(Icons.timer_off_outlined),
                  onPressed: () => setState(() {
                    _minute = null;
                    _reminders = _reminders
                        .where(EventFormPage.allDayReminders.contains)
                        .toList();
                  }),
                ),
              if (due != null)
                IconButton(
                  key: TaskFormPage.clearDueKey,
                  tooltip: l10n.taskRemoveDue,
                  icon: const Icon(Icons.event_busy_outlined),
                  onPressed: _clearDue,
                ),
            ],
          ),
        ),
        _Section(
          label: l10n.taskPriority,
          child: SegmentedButton<TaskPriority>(
            showSelectedIcon: false,
            segments: [
              for (final p in TaskPriority.values)
                ButtonSegment(
                  value: p,
                  label: Text(
                    TaskLabels.priority(l10n, p),
                    key: TaskFormPage.priorityKey(p),
                  ),
                ),
            ],
            selected: {_priority},
            onSelectionChanged: (s) => setState(() => _priority = s.single),
          ),
        ),
        if (due != null) ...[
          ListTile(
            key: TaskFormPage.repeatKey,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.repeat),
            title: Text(l10n.eventRepeat),
            subtitle: Text(EventLabels.recurrence(l10n, _rrule)),
            onTap: _editRecurrence,
          ),
          _Section(
            label: l10n.eventReminders,
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: [
                for (final minutes in _reminders)
                  InputChip(
                    key: TaskFormPage.reminderKey(minutes),
                    avatar: const Icon(Icons.notifications_outlined),
                    label: Text(
                      EventLabels.reminder(
                        l10n,
                        minutes,
                        allDay: minute == null,
                      ),
                    ),
                    deleteButtonTooltipMessage: l10n.eventRemoveReminder,
                    onDeleted: () => setState(
                      () => _reminders = [..._reminders]..remove(minutes),
                    ),
                  ),
                if (_offered.any((m) => !_reminders.contains(m)))
                  ActionChip(
                    key: TaskFormPage.addReminderKey,
                    avatar: const Icon(Icons.add),
                    label: Text(l10n.eventAddReminder),
                    onPressed: _addReminder,
                  ),
              ],
            ),
          ),
        ],
        TextField(
          key: TaskFormPage.noteKey,
          controller: _note,
          minLines: 3,
          maxLines: null,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: l10n.taskNoteLabel),
        ),
      ],
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close(explicit: false));
      },
      child: PageShortcuts(
        autofocus: widget.taskId != null,
        onEscape: () => _close(explicit: false),
        child: Scaffold(
          appBar: AppBar(
            title: Text(_original == null ? l10n.newTask : l10n.editTask),
            actions: [
              TextButton(
                key: TaskFormPage.saveKey,
                onPressed: () => _close(explicit: true),
                child: Text(l10n.save),
              ),
              if (_original != null)
                PopupMenuButton<void>(
                  key: TaskFormPage.menuKey,
                  tooltip: l10n.moreActions,
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      key: TaskFormPage.deleteKey,
                      onTap: () => unawaited(_delete()),
                      child: ListTile(
                        leading: const Icon(Icons.delete_outline),
                        title: Text(l10n.taskDelete),
                      ),
                    ),
                  ],
                ),
            ],
          ),
          body: Scrollbar(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSizes.editorMaxWidth,
                  ),
                  child: fields,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const new({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: AppSpacing.sm,
      children: [
        Text(label, style: context.textTheme.labelLarge),
        child,
      ],
    );
  }
}
