import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/calendar/domain/recurrence_spec.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_labels.dart';
import 'package:material_ui/material_ui.dart';

/// Keys of the recurrence sheet.
abstract final class RecurrenceSheetKeys {
  static ValueKey<String> frequency(RecurrenceFrequency? f) =>
      ValueKey('recurrence.freq.${f?.name ?? 'none'}');
  static ValueKey<String> weekday(int day) =>
      ValueKey('recurrence.weekday.$day');
  static ValueKey<String> end(RecurrenceEnd end) =>
      ValueKey('recurrence.end.${end.name}');
  static const ValueKey<String> intervalMinus = ValueKey('recurrence.int.-');
  static const ValueKey<String> intervalPlus = ValueKey('recurrence.int.+');
  static const ValueKey<String> until = ValueKey('recurrence.until');
  static const ValueKey<String> countMinus = ValueKey('recurrence.count.-');
  static const ValueKey<String> countPlus = ValueKey('recurrence.count.+');
  static const ValueKey<String> done = ValueKey('recurrence.done');
}

/// Edits a recurrence. Returns `null` when dismissed, otherwise the choice
/// (`spec == null` = does not repeat). [start] is the series start date
/// (floating): weekly rules default to its weekday, "until" cannot be
/// earlier.
Future<({RecurrenceSpec? spec})?> showRecurrenceSheet(
  BuildContext context, {
  required RecurrenceSpec? current,
  required DateTime start,
}) {
  return showModalBottomSheet<({RecurrenceSpec? spec})>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => _RecurrenceSheet(current: current, start: start),
  );
}

class _RecurrenceSheet extends StatefulWidget {
  const new({required this.current, required this.start});

  final RecurrenceSpec? current;
  final DateTime start;

  @override
  State<_RecurrenceSheet> createState() => _RecurrenceSheetState();
}

class _RecurrenceSheetState extends State<_RecurrenceSheet> {
  static const int _defaultCount = 10;

  RecurrenceFrequency? _frequency;
  int _interval = 1;
  Set<int> _weekdays = {};
  RecurrenceEnd _end = RecurrenceEnd.never;
  late DateTime _until;
  int _count = _defaultCount;

  @override
  void initState() {
    super.initState();
    final c = widget.current;
    _frequency = c?.frequency;
    _interval = c?.interval ?? 1;
    _weekdays = {...?c?.weekdays};
    _end = c?.end ?? RecurrenceEnd.never;
    _until =
        c?.until ??
        DateTime.utc(
          widget.start.year,
          widget.start.month + 1,
          widget.start.day,
        );
    _count = c?.count ?? _defaultCount;
  }

  RecurrenceSpec? get _spec {
    final f = _frequency;
    if (f == null) return null;
    return RecurrenceSpec(
      frequency: f,
      interval: _interval,
      weekdays: f == RecurrenceFrequency.weekly
          ? (_weekdays.isEmpty ? {widget.start.weekday} : _weekdays)
          : const {},
      end: _end,
      until: _end == RecurrenceEnd.until ? _until : null,
      count: _end == RecurrenceEnd.count ? _count : null,
    );
  }

  Future<void> _pickUntil() async {
    final first = DateTime(
      widget.start.year,
      widget.start.month,
      widget.start.day,
    );
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(_until.year, _until.month, _until.day),
      firstDate: first,
      lastDate: DateTime(first.year + 100),
    );
    if (picked == null) return;
    setState(
      () => _until = DateTime.utc(picked.year, picked.month, picked.day),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final spec = _spec;
    final frequency = _frequency;
    final options = <(RecurrenceFrequency?, String)>[
      (null, l10n.recurrenceOptionNone),
      (RecurrenceFrequency.daily, l10n.recurrenceOptionDaily),
      (RecurrenceFrequency.weekly, l10n.recurrenceOptionWeekly),
      (RecurrenceFrequency.monthly, l10n.recurrenceOptionMonthly),
      (RecurrenceFrequency.yearly, l10n.recurrenceOptionYearly),
    ];
    final weekdayNames = EventLabels.weekdays(l10n);

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: AppSpacing.lg,
        children: [
          Text(l10n.eventRepeat, style: context.textTheme.titleLarge),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final (f, label) in options)
                ChoiceChip(
                  key: RecurrenceSheetKeys.frequency(f),
                  label: Text(label),
                  selected: frequency == f,
                  onSelected: (_) => setState(() => _frequency = f),
                ),
            ],
          ),
          if (frequency != null) ...[
            _Labeled(
              label: l10n.recurrenceInterval,
              child: _Stepper(
                minusKey: RecurrenceSheetKeys.intervalMinus,
                plusKey: RecurrenceSheetKeys.intervalPlus,
                text: EventLabels.frequency(l10n, frequency, _interval),
                onMinus: _interval > 1
                    ? () => setState(() => _interval--)
                    : null,
                onPlus: _interval < RecurrenceSpec.maxInterval
                    ? () => setState(() => _interval++)
                    : null,
              ),
            ),
            if (frequency == RecurrenceFrequency.weekly)
              _Labeled(
                label: l10n.recurrenceDays,
                child: Wrap(
                  spacing: AppSpacing.xs,
                  runSpacing: AppSpacing.xs,
                  children: [
                    for (var d = DateTime.monday; d <= DateTime.sunday; d++)
                      FilterChip(
                        key: RecurrenceSheetKeys.weekday(d),
                        label: Text(weekdayNames[d - 1]),
                        selected: spec!.weekdays.contains(d),
                        onSelected: (on) => setState(() {
                          final days = {...spec.weekdays};
                          on ? days.add(d) : days.remove(d);
                          // At least one day stays selected.
                          if (days.isNotEmpty) _weekdays = days;
                        }),
                      ),
                  ],
                ),
              ),
            _Labeled(
              label: l10n.recurrenceEnd,
              child: Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final (end, label) in [
                    (RecurrenceEnd.never, l10n.recurrenceEndNever),
                    (RecurrenceEnd.until, l10n.recurrenceEndUntil),
                    (RecurrenceEnd.count, l10n.recurrenceEndCount),
                  ])
                    ChoiceChip(
                      key: RecurrenceSheetKeys.end(end),
                      label: Text(label),
                      selected: _end == end,
                      onSelected: (_) => setState(() => _end = end),
                    ),
                ],
              ),
            ),
            if (_end == RecurrenceEnd.until)
              OutlinedButton.icon(
                key: RecurrenceSheetKeys.until,
                onPressed: _pickUntil,
                icon: const Icon(Icons.event_outlined),
                label: Text(EventLabels.date(l10n, _until)),
              ),
            if (_end == RecurrenceEnd.count)
              _Stepper(
                minusKey: RecurrenceSheetKeys.countMinus,
                plusKey: RecurrenceSheetKeys.countPlus,
                text: l10n.recurrenceCountValue(_count),
                onMinus: _count > 1 ? () => setState(() => _count--) : null,
                onPlus: _count < RecurrenceSpec.maxCount
                    ? () => setState(() => _count++)
                    : null,
              ),
          ],
          Text(
            spec == null
                ? l10n.recurrenceNone
                : EventLabels.recurrenceSpec(l10n, spec),
            style: context.textTheme.bodyMedium?.copyWith(
              color: context.colorScheme.onSurfaceVariant,
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton(
              key: RecurrenceSheetKeys.done,
              onPressed: () => Navigator.of(context).pop((spec: spec)),
              child: Text(l10n.done),
            ),
          ),
        ],
      ),
    );
  }
}

class _Labeled extends StatelessWidget {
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

class _Stepper extends StatelessWidget {
  const new({
    required this.minusKey,
    required this.plusKey,
    required this.text,
    required this.onMinus,
    required this.onPlus,
  });

  final Key minusKey;
  final Key plusKey;
  final String text;
  final VoidCallback? onMinus;
  final VoidCallback? onPlus;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Row(
      children: [
        IconButton.outlined(
          key: minusKey,
          tooltip: l10n.decrease,
          onPressed: onMinus,
          icon: const Icon(Icons.remove),
        ),
        Expanded(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: context.textTheme.bodyLarge,
          ),
        ),
        IconButton.outlined(
          key: plusKey,
          tooltip: l10n.increase,
          onPressed: onPlus,
          icon: const Icon(Icons.add),
        ),
      ],
    );
  }
}
