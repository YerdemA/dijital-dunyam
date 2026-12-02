import 'dart:async';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/features/calendar/data/calendar_providers.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/calendar/domain/event_repository.dart';
import 'package:dijital_dunyam/features/calendar/domain/recurrence_spec.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_actions.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_labels.dart';
import 'package:dijital_dunyam/features/calendar/presentation/recurrence_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

/// Create / edit an event. Leaving with a title saves (like the other
/// forms); edits of a recurring event apply to the whole series.
class EventFormPage extends ConsumerStatefulWidget {
  /// [eventId] `null` = new event on [initialDay] (default: today).
  /// [occurrenceStart] = the occurrence it was opened from.
  const new({
    required this.eventId,
    this.initialDay,
    this.occurrenceStart,
    super.key,
  });

  final String? eventId;
  final DateTime? initialDay;
  final DateTime? occurrenceStart;

  static const ValueKey<String> titleKey = ValueKey('eventForm.title');
  static const ValueKey<String> allDayKey = ValueKey('eventForm.allDay');
  static const ValueKey<String> startDateKey = ValueKey('eventForm.startDate');
  static const ValueKey<String> startTimeKey = ValueKey('eventForm.startTime');
  static const ValueKey<String> endDateKey = ValueKey('eventForm.endDate');
  static const ValueKey<String> endTimeKey = ValueKey('eventForm.endTime');
  static const ValueKey<String> repeatKey = ValueKey('eventForm.repeat');
  static const ValueKey<String> addReminderKey = ValueKey('eventForm.addRem');
  static const ValueKey<String> noteKey = ValueKey('eventForm.note');
  static const ValueKey<String> saveKey = ValueKey('eventForm.save');
  static const ValueKey<String> menuKey = ValueKey('eventForm.menu');
  static const ValueKey<String> deleteKey = ValueKey('eventForm.delete');
  static ValueKey<String> reminderKey(int minutes) =>
      ValueKey('eventForm.reminder.$minutes');
  static ValueKey<String> reminderOptionKey(int minutes) =>
      ValueKey('eventForm.reminderOption.$minutes');
  static ValueKey<String> colorKey(EventColor? color) =>
      ValueKey('eventForm.color.${color?.name ?? 'none'}');

  /// Offsets offered for timed / all-day events (minutes).
  static const List<int> timedReminders = [
    0, 5, 10, 15, 30, 60, 120, 1440, 2880, 10080, //
  ];
  static const List<int> allDayReminders = [0, 1440, 2880, 10080];

  /// Reminders of a new event.
  static const List<int> defaultTimedReminders = [10];
  static const List<int> defaultAllDayReminders = [0];

  @override
  ConsumerState<EventFormPage> createState() => _EventFormPageState();
}

class _EventFormPageState extends ConsumerState<EventFormPage> {
  late final EventRepository _repo;

  Event? _original;
  bool _loaded = false;
  bool _missing = false;
  bool _closing = false;

  final _title = TextEditingController();
  final _note = TextEditingController();
  bool _allDay = false;

  /// Wall-clock times (UTC-flagged, like the recurrence engine) in the
  /// device zone. All-day events use only their dates (end inclusive).
  late DateTime _start;
  late DateTime _end;
  String? _rrule;
  List<int> _reminders = EventFormPage.defaultTimedReminders;
  EventColor? _color;
  bool _showTitleError = false;

  static DateTime _wall(DateTime utc) {
    final t = tz.TZDateTime.from(utc, tz.local);
    return DateTime.utc(t.year, t.month, t.day, t.hour, t.minute);
  }

  static DateTime _instant(DateTime wall) => tz.TZDateTime(
    tz.local,
    wall.year,
    wall.month,
    wall.day,
    wall.hour,
    wall.minute,
  ).toUtc();

  static DateTime _dateOf(DateTime wall) =>
      DateTime.utc(wall.year, wall.month, wall.day);

  @override
  void initState() {
    super.initState();
    _repo = ref.read(eventRepositoryProvider);
    final now = _wall(clock.now());
    final day = widget.initialDay ?? _dateOf(now);
    final hour = day == _dateOf(now)
        ? (now.hour + 1).clamp(0, 23)
        : EventTimes.allDayReminderHour;
    _start = day.add(Duration(hours: hour));
    _end = _start.add(const Duration(hours: 1));
    if (widget.eventId == null) {
      _loaded = true;
    } else {
      unawaited(_load(widget.eventId!));
    }
  }

  Future<void> _load(String id) async {
    final event = await _repo.getEvent(id);
    if (!mounted) return;
    setState(() {
      _loaded = true;
      _missing = event == null;
      _original = event;
      if (event == null) return;
      _title.text = event.title;
      _note.text = event.note ?? '';
      _allDay = event.allDay;
      if (event.allDay) {
        _start = event.start.add(
          const Duration(hours: EventTimes.allDayReminderHour),
        );
        _end = event.end.add(
          const Duration(hours: EventTimes.allDayReminderHour + 1),
        );
      } else {
        _start = _wall(event.start);
        _end = _wall(event.end);
      }
      _rrule = event.rrule;
      _reminders = event.reminderMinutes;
      _color = event.color;
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  static String? _orNull(String text) {
    final t = text.trim();
    return t.isEmpty ? null : t;
  }

  DateTime get _startValue => _allDay ? _dateOf(_start) : _instant(_start);
  DateTime get _endValue => _allDay ? _dateOf(_end) : _instant(_end);

  /// The edited event, or `null` when nothing changed.
  Event? _edited(Event original) {
    var edited = original.copyWith(
      title: _title.text.trim(),
      allDay: _allDay,
      start: _startValue,
      end: _endValue,
      rrule: _rrule,
      color: _color,
      note: _orNull(_note.text),
      reminderMinutes: _reminders,
    );
    if (edited == original) return null;
    final timesChanged =
        edited.allDay != original.allDay ||
        edited.start != original.start ||
        edited.end != original.end ||
        edited.rrule != original.rrule;
    // Wall times were entered in the device zone: anchor the series there.
    if (timesChanged && !_allDay) {
      edited = edited.copyWith(timeZone: tz.local.name);
    }
    return edited;
  }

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
      await _repo.createEvent(
        title: title,
        allDay: _allDay,
        start: _startValue,
        end: _endValue,
        rrule: _rrule,
        color: _color,
        note: _orNull(_note.text),
        reminderMinutes: _reminders,
      );
    } else if (_edited(original) case final edited?) {
      await _repo.updateEvent(edited);
    }
    return true;
  }

  Future<void> _close({required bool explicit}) async {
    if (_closing) return;
    _closing = true;
    final navigator = Navigator.of(context);
    final canClose = _missing || await _save(explicit: explicit);
    if (!canClose) {
      _closing = false;
      return;
    }
    if (mounted) navigator.pop();
  }

  Future<void> _delete() async {
    final original = _original;
    if (original == null) return;
    final navigator = Navigator.of(context);
    final deleted = await deleteEventWithUndo(
      context,
      repository: _repo,
      event: original,
      occurrenceStart: widget.occurrenceStart,
    );
    if (!deleted || !mounted) return;
    _closing = true;
    navigator.pop();
  }

  // --- Date / time editing ---------------------------------------------

  Future<DateTime?> _pickDate(DateTime current, {DateTime? first}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(current.year, current.month, current.day),
      firstDate: first == null
          ? DateTime(current.year - 100)
          : DateTime(first.year, first.month, first.day),
      lastDate: DateTime(current.year + 100),
    );
    return picked == null
        ? null
        : DateTime.utc(picked.year, picked.month, picked.day);
  }

  Future<TimeOfDay?> _pickTime(DateTime current) => showTimePicker(
    context: context,
    initialTime: TimeOfDay(hour: current.hour, minute: current.minute),
  );

  /// Moves the start and keeps the duration.
  void _setStart(DateTime start) {
    final duration = _end.difference(_start);
    setState(() {
      _start = start;
      _end = start.add(duration);
    });
  }

  /// Sets the end; never before the start.
  void _setEnd(DateTime end) {
    setState(() {
      if (_allDay) {
        _end = _dateOf(end).isBefore(_dateOf(_start))
            ? _dateOf(_start)
                  .add(Duration(hours: end.hour, minutes: end.minute))
            : end;
      } else {
        _end = end.isBefore(_start) ? _start : end;
      }
    });
  }

  Future<void> _editStartDate() async {
    final day = await _pickDate(_start);
    if (day == null) return;
    _setStart(day.add(Duration(hours: _start.hour, minutes: _start.minute)));
  }

  Future<void> _editStartTime() async {
    final time = await _pickTime(_start);
    if (time == null) return;
    _setStart(
      _dateOf(_start).add(Duration(hours: time.hour, minutes: time.minute)),
    );
  }

  Future<void> _editEndDate() async {
    final day = await _pickDate(_end, first: _start);
    if (day == null) return;
    _setEnd(day.add(Duration(hours: _end.hour, minutes: _end.minute)));
  }

  Future<void> _editEndTime() async {
    final time = await _pickTime(_end);
    if (time == null) return;
    _setEnd(
      _dateOf(_end).add(Duration(hours: time.hour, minutes: time.minute)),
    );
  }

  void _setAllDay(bool allDay) {
    final offered = allDay
        ? EventFormPage.allDayReminders
        : EventFormPage.timedReminders;
    final kept = _reminders.where(offered.contains).toList();
    setState(() {
      _allDay = allDay;
      if (kept.isEmpty && _reminders.isNotEmpty) {
        _reminders = allDay
            ? EventFormPage.defaultAllDayReminders
            : EventFormPage.defaultTimedReminders;
      } else {
        _reminders = kept;
      }
      if (!allDay && !_end.isAfter(_start)) {
        _end = _start.add(const Duration(hours: 1));
      }
    });
  }

  Future<void> _editRecurrence() async {
    final rrule = _rrule;
    final result = await showRecurrenceSheet(
      context,
      current: rrule == null ? null : RecurrenceSpec.tryParse(rrule),
      start: _dateOf(_start),
    );
    if (result == null) return;
    setState(() => _rrule = result.spec?.toRrule());
  }

  Future<void> _addReminder() async {
    final l10n = context.l10n;
    final offered =
        (_allDay ? EventFormPage.allDayReminders : EventFormPage.timedReminders)
            .where((m) => !_reminders.contains(m))
            .toList();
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
              key: EventFormPage.reminderOptionKey(minutes),
              leading: const Icon(Icons.notifications_outlined),
              title: Text(EventLabels.reminder(l10n, minutes, allDay: _allDay)),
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
            ? Center(child: Text(l10n.eventNotFound))
            : const SizedBox.shrink(),
      );
    }
    final recurring = _rrule != null;
    final offered = _allDay
        ? EventFormPage.allDayReminders
        : EventFormPage.timedReminders;

    final fields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.lg,
      children: [
        TextField(
          key: EventFormPage.titleKey,
          controller: _title,
          autofocus: widget.eventId == null,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: l10n.eventTitleLabel,
            errorText: _showTitleError ? l10n.eventTitleRequired : null,
          ),
          onChanged: (_) {
            if (_showTitleError) setState(() => _showTitleError = false);
          },
        ),
        SwitchListTile(
          key: EventFormPage.allDayKey,
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.eventAllDay),
          value: _allDay,
          onChanged: _setAllDay,
        ),
        _DateTimeRow(
          label: l10n.eventStarts,
          date: _start,
          showTime: !_allDay,
          dateKey: EventFormPage.startDateKey,
          timeKey: EventFormPage.startTimeKey,
          onDate: _editStartDate,
          onTime: _editStartTime,
        ),
        _DateTimeRow(
          label: l10n.eventEnds,
          date: _end,
          showTime: !_allDay,
          dateKey: EventFormPage.endDateKey,
          timeKey: EventFormPage.endTimeKey,
          onDate: _editEndDate,
          onTime: _editEndTime,
        ),
        ListTile(
          key: EventFormPage.repeatKey,
          contentPadding: EdgeInsets.zero,
          leading: const Icon(Icons.repeat),
          title: Text(l10n.eventRepeat),
          subtitle: Text(
            recurring && widget.occurrenceStart != null
                ? '${EventLabels.recurrence(l10n, _rrule)}\n'
                      '${l10n.eventSeriesNote}'
                : EventLabels.recurrence(l10n, _rrule),
          ),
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
                  key: EventFormPage.reminderKey(minutes),
                  avatar: const Icon(Icons.notifications_outlined),
                  label: Text(
                    EventLabels.reminder(l10n, minutes, allDay: _allDay),
                  ),
                  deleteButtonTooltipMessage: l10n.eventRemoveReminder,
                  onDeleted: () => setState(
                    () => _reminders = [..._reminders]..remove(minutes),
                  ),
                ),
              if (offered.any((m) => !_reminders.contains(m)))
                ActionChip(
                  key: EventFormPage.addReminderKey,
                  avatar: const Icon(Icons.add),
                  label: Text(l10n.eventAddReminder),
                  onPressed: _addReminder,
                ),
            ],
          ),
        ),
        _Section(
          label: l10n.eventColor,
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final color in <EventColor?>[null, ...EventColor.values])
                _Swatch(
                  key: EventFormPage.colorKey(color),
                  color: color,
                  selected: color == _color,
                  onTap: () => setState(() => _color = color),
                ),
            ],
          ),
        ),
        TextField(
          key: EventFormPage.noteKey,
          controller: _note,
          minLines: 3,
          maxLines: null,
          keyboardType: TextInputType.multiline,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: l10n.eventNoteLabel),
        ),
      ],
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close(explicit: false));
      },
      child: PageShortcuts(
        // A new event focuses its title field instead.
        autofocus: widget.eventId != null,
        onEscape: () => _close(explicit: false),
        child: Scaffold(
          appBar: AppBar(
            title: Text(_original == null ? l10n.newEvent : l10n.editEvent),
            actions: [
              TextButton(
                key: EventFormPage.saveKey,
                onPressed: () => _close(explicit: true),
                child: Text(l10n.save),
              ),
              if (_original != null)
                PopupMenuButton<void>(
                  key: EventFormPage.menuKey,
                  tooltip: l10n.moreActions,
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      key: EventFormPage.deleteKey,
                      onTap: () => unawaited(_delete()),
                      child: ListTile(
                        leading: const Icon(Icons.delete_outline),
                        title: Text(l10n.eventDelete),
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

class _DateTimeRow extends StatelessWidget {
  const new({
    required this.label,
    required this.date,
    required this.showTime,
    required this.dateKey,
    required this.timeKey,
    required this.onDate,
    required this.onTime,
  });

  final String label;

  /// Wall-clock value (UTC-flagged).
  final DateTime date;
  final bool showTime;
  final Key dateKey;
  final Key timeKey;
  final VoidCallback onDate;
  final VoidCallback onTime;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.sm,
      children: [
        Text(label, style: context.textTheme.labelLarge),
        Row(
          spacing: AppSpacing.sm,
          children: [
            Expanded(
              child: OutlinedButton.icon(
                key: dateKey,
                onPressed: onDate,
                icon: const Icon(Icons.event_outlined),
                label: Text(EventLabels.date(l10n, date)),
              ),
            ),
            if (showTime)
              OutlinedButton.icon(
                key: timeKey,
                onPressed: onTime,
                icon: const Icon(Icons.schedule),
                label: Text(
                  EventLabels.time(
                    l10n,
                    DateTime(
                      date.year,
                      date.month,
                      date.day,
                      date.hour,
                      date.minute,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ],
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

class _Swatch extends StatelessWidget {
  const new({
    required this.color,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final EventColor? color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final label = color.label(context.l10n);
    return Tooltip(
      message: label,
      child: Semantics(
        selected: selected,
        button: true,
        label: label,
        excludeSemantics: true,
        child: InkResponse(
          onTap: onTap,
          radius: AppSizes.minTapTarget / 2,
          child: SizedBox.square(
            dimension: AppSizes.minTapTarget,
            child: Center(
              child: AnimatedContainer(
                duration: AppMotion.fast,
                width: AppSizes.colorSwatch,
                height: AppSizes.colorSwatch,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: color.resolve(context),
                  border: Border.all(
                    color: selected ? scheme.onSurface : scheme.outlineVariant,
                    width: selected
                        ? AppSizes.selectedBorder
                        : AppSizes.hairline,
                  ),
                ),
                child: selected
                    ? Icon(
                        Icons.check,
                        size: AppSizes.iconSm,
                        color: scheme.surface,
                      )
                    : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
