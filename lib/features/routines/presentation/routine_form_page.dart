import 'dart:async';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/color_swatch_button.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/core/widgets/undo_snack_bar.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_view.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_labels.dart';
import 'package:dijital_dunyam/features/routines/data/routines_providers.dart';
import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:dijital_dunyam/features/routines/domain/routine_repository.dart';
import 'package:dijital_dunyam/features/routines/presentation/routine_labels.dart';
import 'package:dijital_dunyam/features/settings/presentation/first_reminder_prompt.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

/// Create / edit a routine. Leaving with a name and valid fields saves (like
/// the other forms).
class RoutineFormPage extends ConsumerStatefulWidget {
  /// [routineId] `null` = new routine.
  const new({required this.routineId, super.key});

  final String? routineId;

  static const ValueKey<String> nameKey = ValueKey('routineForm.name');
  static const ValueKey<String> saveKey = ValueKey('routineForm.save');
  static const ValueKey<String> menuKey = ValueKey('routineForm.menu');
  static const ValueKey<String> deleteKey = ValueKey('routineForm.delete');
  static const ValueKey<String> startDateKey = ValueKey('routineForm.start');
  static const ValueKey<String> intervalDownKey = ValueKey(
    'routineForm.interval.down',
  );
  static const ValueKey<String> intervalUpKey = ValueKey(
    'routineForm.interval.up',
  );
  static const ValueKey<String> goalDownKey = ValueKey('routineForm.goal.down');
  static const ValueKey<String> goalUpKey = ValueKey('routineForm.goal.up');
  static ValueKey<String> periodKey(RoutineFrequency f) =>
      ValueKey('routineForm.period.${f.name}');
  static const ValueKey<String> addTimeKey = ValueKey('routineForm.addTime');
  static const ValueKey<String> remindKey = ValueKey('routineForm.remind');
  static ValueKey<String> frequencyKey(RoutineFrequency f) =>
      ValueKey('routineForm.frequency.${f.name}');
  static ValueKey<String> weekdayKey(int day) =>
      ValueKey('routineForm.weekday.$day');
  static ValueKey<String> timeKey(int minutes) =>
      ValueKey('routineForm.time.$minutes');
  static ValueKey<String> iconKey(RoutineIcon icon) =>
      ValueKey('routineForm.icon.${icon.name}');
  static ValueKey<String> colorKey(RoutineColor? color) =>
      ValueKey('routineForm.color.${color?.name ?? 'default'}');

  /// Time offered first by "Saat ekle".
  static const int defaultTime = 8 * 60;

  @override
  ConsumerState<RoutineFormPage> createState() => _RoutineFormPageState();
}

class _RoutineFormPageState extends ConsumerState<RoutineFormPage> {
  late final RoutineRepository _repo;

  Routine? _original;
  bool _loaded = false;
  bool _missing = false;
  bool _closing = false;
  bool _showErrors = false;

  final _name = TextEditingController();
  RoutineFrequency _frequency = RoutineFrequency.daily;
  Set<int> _weekdays = {};
  int _interval = 2;

  /// Times per period of a flexible routine.
  int _goal = 3;
  late DateTime _startDate;
  List<int> _times = const [];
  bool _remind = true;
  RoutineIcon _icon = RoutineIcon.check;
  RoutineColor? _color;

  @override
  void initState() {
    super.initState();
    _repo = ref.read(routineRepositoryProvider);
    _startDate = CalendarView.dayOf(clock.now(), tz.local);
    final id = widget.routineId;
    if (id == null) {
      _loaded = true;
    } else {
      unawaited(_load(id));
    }
  }

  Future<void> _load(String id) async {
    final routine = await _repo.getRoutine(id);
    if (!mounted) return;
    setState(() {
      _loaded = true;
      _missing = routine == null;
      _original = routine;
      if (routine == null) return;
      _name.text = routine.name;
      _frequency = routine.frequency;
      _weekdays = routine.weekdays.toSet();
      _interval = routine.frequency == RoutineFrequency.interval
          ? routine.intervalDays
          : 2;
      if (routine.frequency.isFlexible) _goal = routine.intervalDays;
      _startDate = routine.startDate;
      _times = routine.times;
      _remind = routine.remind;
      _icon = routine.icon;
      _color = routine.color;
    });
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  bool get _weekdaysMissing =>
      _frequency == RoutineFrequency.weekdays && _weekdays.isEmpty;

  /// Saves when valid; returns whether the form may close.
  Future<bool> _save({required bool explicit}) async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      if (explicit) {
        setState(() => _showErrors = true);
        return false;
      }
      return true; // Leaving without a name discards the changes.
    }
    if (_weekdaysMissing) {
      // Never drop what was typed: show the problem instead.
      setState(() => _showErrors = true);
      return false;
    }
    final weekdays = _weekdays.toList()..sort();
    final interval = _frequency.isFlexible
        ? _goal
        : _frequency == RoutineFrequency.interval
        ? _interval
        : 1;
    final original = _original;
    if (original == null) {
      await _repo.createRoutine(
        name: name,
        startDate: _startDate,
        frequency: _frequency,
        weekdays: weekdays,
        intervalDays: interval,
        times: _times,
        remind: _remind,
        icon: _icon,
        color: _color,
      );
    } else {
      final edited = original.copyWith(
        name: name,
        startDate: _startDate,
        frequency: _frequency,
        weekdays: weekdays,
        intervalDays: interval,
        times: _times,
        remind: _remind,
        icon: _icon,
        color: _color,
      );
      if (edited != original) await _repo.updateRoutine(edited);
    }
    return true;
  }

  Future<void> _close({required bool explicit}) async {
    if (_closing) return;
    _closing = true;
    final navigator = Navigator.of(context);
    final remind =
        !_missing &&
        _name.text.trim().isNotEmpty &&
        _remind &&
        _times.isNotEmpty;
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
    _closing = true;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = context.l10n;
    final repo = _repo;
    await repo.deleteRoutine(original.id);
    showUndoSnackBar(
      messenger,
      message: l10n.routineDeleted,
      undoLabel: l10n.undo,
      onUndo: () => unawaited(repo.restoreRoutine(original.id)),
    );
    if (mounted) navigator.pop();
  }

  Future<void> _addTime() async {
    final initial = _times.isEmpty ? RoutineFormPage.defaultTime : _times.last;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial ~/ 60, minute: initial % 60),
    );
    if (picked == null || !mounted) return;
    final minutes = picked.hour * 60 + picked.minute;
    setState(() => _times = ({..._times, minutes}.toList()..sort()));
  }

  Future<void> _pickStartDate() async {
    final current = _startDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(current.year, current.month, current.day),
      firstDate: DateTime(current.year - 10),
      lastDate: DateTime(current.year + 10),
    );
    if (picked == null || !mounted) return;
    setState(
      () => _startDate = DateTime.utc(picked.year, picked.month, picked.day),
    );
  }

  /// Week or month, how many times, and a hint (flexible routines).
  List<Widget> _goalControls(BuildContext context) {
    final l10n = context.l10n;
    final max = _frequency == RoutineFrequency.timesPerMonth
        ? RoutineSchedule.maxPerMonth
        : RoutineSchedule.maxPerWeek;
    return [
      SegmentedButton<RoutineFrequency>(
        showSelectedIcon: false,
        segments: [
          ButtonSegment(
            value: RoutineFrequency.timesPerWeek,
            label: Text(
              l10n.routinePeriodWeek,
              key: RoutineFormPage.periodKey(RoutineFrequency.timesPerWeek),
            ),
          ),
          ButtonSegment(
            value: RoutineFrequency.timesPerMonth,
            label: Text(
              l10n.routinePeriodMonth,
              key: RoutineFormPage.periodKey(RoutineFrequency.timesPerMonth),
            ),
          ),
        ],
        selected: {_frequency},
        onSelectionChanged: (s) => setState(() {
          _frequency = s.single;
          if (_frequency == RoutineFrequency.timesPerWeek &&
              _goal > RoutineSchedule.maxPerWeek) {
            _goal = RoutineSchedule.maxPerWeek;
          }
        }),
      ),
      Row(
        children: [
          IconButton(
            key: RoutineFormPage.goalDownKey,
            tooltip: l10n.decrease,
            icon: const Icon(Icons.remove),
            onPressed: _goal > 1 ? () => setState(() => _goal--) : null,
          ),
          Expanded(
            child: Text(
              _frequency == RoutineFrequency.timesPerMonth
                  ? l10n.routineTimesPerMonth(_goal)
                  : l10n.routineTimesPerWeek(_goal),
              textAlign: TextAlign.center,
              style: context.textTheme.titleMedium,
            ),
          ),
          IconButton(
            key: RoutineFormPage.goalUpKey,
            tooltip: l10n.increase,
            icon: const Icon(Icons.add),
            onPressed: _goal < max ? () => setState(() => _goal++) : null,
          ),
        ],
      ),
      Text(
        l10n.routineFlexibleHint,
        style: context.textTheme.bodySmall?.copyWith(
          color: context.colorScheme.onSurfaceVariant,
        ),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    if (!_loaded || _missing) {
      return Scaffold(
        appBar: AppBar(),
        body: _missing
            ? Center(child: Text(l10n.routineNotFound))
            : const SizedBox.shrink(),
      );
    }
    final accent = _color.resolve(context);
    final weekdayNames = EventLabels.weekdays(l10n);

    final fields = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.lg,
      children: [
        TextField(
          key: RoutineFormPage.nameKey,
          controller: _name,
          autofocus: widget.routineId == null,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: l10n.routineNameLabel,
            errorText: _showErrors && _name.text.trim().isEmpty
                ? l10n.routineNameRequired
                : null,
          ),
          onChanged: (_) => setState(() {}),
        ),
        _Section(
          label: l10n.routineIconLabel,
          child: Wrap(
            children: [
              for (final icon in RoutineIcon.values)
                _IconChoice(
                  key: RoutineFormPage.iconKey(icon),
                  icon: icon,
                  color: accent,
                  selected: icon == _icon,
                  onTap: () => setState(() => _icon = icon),
                ),
            ],
          ),
        ),
        _Section(
          label: l10n.routineColorLabel,
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final color in <RoutineColor?>[null, ...RoutineColor.values])
                ColorSwatchButton(
                  key: RoutineFormPage.colorKey(color),
                  color: color.resolve(context),
                  label: color.label(l10n),
                  selected: color == _color,
                  onTap: () => setState(() => _color = color),
                ),
            ],
          ),
        ),
        _Section(
          label: l10n.routineFrequencyLabel,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.md,
            children: [
              SizedBox(
                width: double.infinity,
                child: SegmentedButton<RoutineFrequency>(
                  showSelectedIcon: false,
                  // The goal segment stands for both flexible periods.
                  segments: [
                    for (final f in const [
                      RoutineFrequency.daily,
                      RoutineFrequency.weekdays,
                      RoutineFrequency.interval,
                      RoutineFrequency.timesPerWeek,
                    ])
                      ButtonSegment(
                        value: f,
                        label: Text(
                          switch (f) {
                            RoutineFrequency.daily =>
                              l10n.routineFrequencyDaily,
                            RoutineFrequency.weekdays =>
                              l10n.routineFrequencyWeekdays,
                            RoutineFrequency.interval =>
                              l10n.routineFrequencyInterval,
                            RoutineFrequency.timesPerWeek ||
                            RoutineFrequency.timesPerMonth =>
                              l10n.routineFrequencyFlexible,
                          },
                          key: RoutineFormPage.frequencyKey(f),
                          textAlign: TextAlign.center,
                        ),
                      ),
                  ],
                  selected: {
                    if (_frequency.isFlexible)
                      RoutineFrequency.timesPerWeek
                    else
                      _frequency,
                  },
                  onSelectionChanged: (s) => setState(() {
                    // Keep the chosen period when coming back to the goal.
                    if (!(s.single.isFlexible && _frequency.isFlexible)) {
                      _frequency = s.single;
                    }
                  }),
                ),
              ),
              if (_frequency.isFlexible) ..._goalControls(context),
              if (_frequency == RoutineFrequency.weekdays) ...[
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    for (var d = DateTime.monday; d <= DateTime.sunday; d++)
                      FilterChip(
                        key: RoutineFormPage.weekdayKey(d),
                        label: Text(weekdayNames[d - 1]),
                        selected: _weekdays.contains(d),
                        onSelected: (on) => setState(() {
                          _weekdays = on
                              ? {..._weekdays, d}
                              : ({..._weekdays}..remove(d));
                        }),
                      ),
                  ],
                ),
                if (_showErrors && _weekdaysMissing)
                  Text(
                    l10n.routineWeekdaysRequired,
                    style: context.textTheme.bodySmall?.copyWith(
                      color: context.colorScheme.error,
                    ),
                  ),
              ],
              if (_frequency == RoutineFrequency.interval) ...[
                Row(
                  children: [
                    IconButton(
                      key: RoutineFormPage.intervalDownKey,
                      tooltip: l10n.decrease,
                      icon: const Icon(Icons.remove),
                      onPressed: _interval > 2
                          ? () => setState(() => _interval--)
                          : null,
                    ),
                    Expanded(
                      child: Text(
                        l10n.routineEveryNDays(_interval),
                        textAlign: TextAlign.center,
                        style: context.textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      key: RoutineFormPage.intervalUpKey,
                      tooltip: l10n.increase,
                      icon: const Icon(Icons.add),
                      onPressed: _interval < RoutineSchedule.maxInterval
                          ? () => setState(() => _interval++)
                          : null,
                    ),
                  ],
                ),
                Row(
                  spacing: AppSpacing.md,
                  children: [
                    Text(l10n.routineStartDate),
                    Expanded(
                      child: OutlinedButton.icon(
                        key: RoutineFormPage.startDateKey,
                        onPressed: _pickStartDate,
                        icon: const Icon(Icons.calendar_today_outlined),
                        label: Text(EventLabels.date(l10n, _startDate)),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        _Section(
          label: l10n.routineTimesLabel,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: AppSpacing.sm,
            children: [
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final t in _times)
                    InputChip(
                      key: RoutineFormPage.timeKey(t),
                      avatar: const Icon(Icons.schedule),
                      label: Text(RoutineLabels.time(l10n, t)),
                      deleteButtonTooltipMessage: l10n.routineRemoveTime(
                        RoutineLabels.time(l10n, t),
                      ),
                      onDeleted: () =>
                          setState(() => _times = [..._times]..remove(t)),
                    ),
                  ActionChip(
                    key: RoutineFormPage.addTimeKey,
                    avatar: const Icon(Icons.add),
                    label: Text(l10n.routineAddTime),
                    onPressed: _addTime,
                  ),
                ],
              ),
              if (_times.isEmpty)
                Text(
                  l10n.routineNoTimes,
                  style: context.textTheme.bodySmall?.copyWith(
                    color: context.colorScheme.onSurfaceVariant,
                  ),
                ),
            ],
          ),
        ),
        SwitchListTile(
          key: RoutineFormPage.remindKey,
          contentPadding: EdgeInsets.zero,
          title: Text(l10n.routineRemind),
          value: _remind && _times.isNotEmpty,
          onChanged: _times.isEmpty
              ? null
              : (on) => setState(() => _remind = on),
        ),
      ],
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close(explicit: false));
      },
      child: PageShortcuts(
        autofocus: widget.routineId != null,
        onEscape: () => _close(explicit: false),
        child: Scaffold(
          appBar: AppBar(
            title: Text(_original == null ? l10n.newRoutine : l10n.editRoutine),
            actions: [
              TextButton(
                key: RoutineFormPage.saveKey,
                onPressed: () => _close(explicit: true),
                child: Text(l10n.save),
              ),
              if (_original != null)
                PopupMenuButton<void>(
                  key: RoutineFormPage.menuKey,
                  tooltip: l10n.moreActions,
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      key: RoutineFormPage.deleteKey,
                      onTap: () => unawaited(_delete()),
                      child: ListTile(
                        leading: const Icon(Icons.delete_outline),
                        title: Text(l10n.routineDelete),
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

class _IconChoice extends StatelessWidget {
  const new({
    required this.icon,
    required this.color,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final RoutineIcon icon;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = icon.label(context.l10n);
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
                  color: selected ? color.withValues(alpha: 0.2) : null,
                  border: selected
                      ? Border.all(color: color, width: AppSizes.selectedBorder)
                      : null,
                ),
                child: Icon(
                  icon.data,
                  size: AppSizes.iconSm,
                  color: selected
                      ? color
                      : context.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
