import 'dart:async';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:dijital_dunyam/features/calendar/domain/device_calendar.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/calendar/domain/holidays.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_page_providers.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_view.dart';
import 'package:dijital_dunyam/features/calendar/presentation/device_calendar_providers.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_labels.dart';
import 'package:dijital_dunyam/features/calendar/presentation/holiday_labels.dart';
import 'package:dijital_dunyam/features/calendar/presentation/holiday_providers.dart';
import 'package:dijital_dunyam/features/tasks/domain/task.dart';
import 'package:dijital_dunyam/features/tasks/presentation/tasks_providers.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

/// Called with the new times of a dragged event.
typedef RescheduleCallback = void Function(
  EventOccurrence occurrence,
  DateTime start,
  DateTime end,
);

/// Week or day view: day headers, an all-day strip and 24 hours of timed
/// items laid out side by side when they overlap. Single (non-repeating)
/// timed events can be dragged to another time or day (mouse: drag; touch:
/// long-press and drag) and lengthened from their bottom edge.
class TimeGrid extends ConsumerStatefulWidget {
  const new({
    required this.days,
    required this.today,
    required this.selected,
    required this.onOpenDay,
    required this.onOpen,
    required this.onMenu,
    required this.onNewAt,
    required this.onReschedule,
    super.key,
  });

  /// Drag steps, in minutes.
  static const int snapMinutes = 15;

  static ValueKey<String> headerKey(DateTime day) =>
      ValueKey('timeGrid.header.${_iso(day)}');

  static ValueKey<String> slotKey(DateTime day, int hour) =>
      ValueKey('timeGrid.slot.${_iso(day)}.$hour');

  static ValueKey<String> blockKey(EventOccurrence o) =>
      ValueKey('timeGrid.block.${o.event.id}.${o.start.toIso8601String()}');

  static ValueKey<String> resizeKey(EventOccurrence o) =>
      ValueKey('timeGrid.resize.${o.event.id}.${o.start.toIso8601String()}');

  static ValueKey<String> allDayKey(String id, DateTime day) =>
      ValueKey('timeGrid.allDay.$id.${_iso(day)}');

  static const ValueKey<String> scrollKey = ValueKey('timeGrid.scroll');

  static String _iso(DateTime day) => day.toIso8601String().substring(0, 10);

  /// Floating days shown side by side (7 = week, 1 = day).
  final List<DateTime> days;
  final DateTime today;
  final DateTime selected;

  /// A day header was tapped (week view: opens that day).
  final ValueChanged<DateTime> onOpenDay;
  final ValueChanged<EventOccurrence> onOpen;
  final void Function(EventOccurrence, Offset) onMenu;

  /// An empty hour was tapped: new event on the day at the minute.
  final void Function(DateTime day, int minute) onNewAt;
  final RescheduleCallback onReschedule;

  @override
  ConsumerState<TimeGrid> createState() => _TimeGridState();
}

class _TimeGridState extends ConsumerState<TimeGrid> {
  /// Hour shown at the top when today is not on the page.
  static const int _defaultFirstHour = 7;

  late final ScrollController _scroll;
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    final now = tz.TZDateTime.from(clock.now(), tz.local);
    final hour = widget.days.contains(widget.today)
        ? (now.hour - 1).clamp(0, 23)
        : _defaultFirstHour;
    _scroll = ScrollController(
      initialScrollOffset: hour * AppSizes.timeGridHour,
    );
    if (widget.days.contains(widget.today)) {
      // Moves the "now" line.
      _ticker = Timer.periodic(const Duration(minutes: 1), (_) {
        if (mounted) setState(() {});
      });
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final days = widget.days;
    final month = CalendarView.monthOf(days.last);
    final events = ref.watch(monthOccurrencesProvider(month)).value ?? const {};
    final people = ref.watch(monthBirthdaysProvider(month)).value ?? const {};
    final phone = ref.watch(monthDeviceEventsProvider(month)).value ?? const {};
    final holidays = ref.watch(monthHolidaysProvider(month)).value ?? const {};
    final tasks = ref.watch(monthTasksProvider(month)).value ?? const {};
    final zone = tz.local;

    final allDay = <DateTime, List<_AllDayItem>>{
      for (final day in days)
        day: [
          for (final h in holidays[day] ?? const <Holiday>[])
            _AllDayItem.holiday(h),
          for (final p in people[day] ?? const <Person>[])
            _AllDayItem.birthday(p),
          for (final t in tasks[day] ?? const <Task>[]) _AllDayItem.task(t),
          for (final o in events[day] ?? const <EventOccurrence>[])
            if (o.event.allDay) _AllDayItem.event(o),
          for (final e in phone[day] ?? const <DeviceEvent>[])
            if (e.isAllDay) _AllDayItem.phone(e),
        ],
    };
    final timed = <DateTime, List<TimedBlock<_TimedItem>>>{
      for (final day in days)
        day: CalendarView.layoutDay<_TimedItem>(
          day,
          [
            for (final o in events[day] ?? const <EventOccurrence>[])
              if (!o.event.allDay) _TimedItem(o.start, o.end, occurrence: o),
            for (final e in phone[day] ?? const <DeviceEvent>[])
              if (!e.isAllDay) _TimedItem(e.start, e.end, phone: e),
          ],
          start: (i) => i.start,
          end: (i) => i.end,
          zone: zone,
        ),
    };
    final dayOff = {
      for (final day in days)
        if ((holidays[day] ?? const <Holiday>[]).any(
          (h) => h.dayOff == DayOff.full,
        ))
          day,
    };
    final hasAllDay = allDay.values.any((items) => items.isNotEmpty);
    final divider = Divider(
      height: AppSizes.hairline,
      thickness: AppSizes.hairline,
      color: context.colorScheme.outlineVariant,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Headers(
          days: days,
          today: widget.today,
          selected: widget.selected,
          dayOff: dayOff,
          onTap: days.length > 1 ? widget.onOpenDay : null,
        ),
        if (hasAllDay) ...[
          divider,
          _AllDayStrip(days: days, items: allDay, onOpen: widget.onOpen),
        ],
        divider,
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final dayWidth =
                  (constraints.maxWidth - AppSizes.timeGridGutter) /
                  days.length;
              return Scrollbar(
                controller: _scroll,
                child: SingleChildScrollView(
                  key: TimeGrid.scrollKey,
                  controller: _scroll,
                  child: SizedBox(
                    height: AppSizes.timeGridHour * 24,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const _HourLabels(),
                        for (final (index, day) in days.indexed)
                          SizedBox(
                            width: dayWidth,
                            child: _DayColumn(
                              day: day,
                              index: index,
                              dayCount: days.length,
                              dayWidth: dayWidth,
                              blocks: timed[day]!,
                              isToday: day == widget.today,
                              onOpen: widget.onOpen,
                              onMenu: widget.onMenu,
                              onNewAt: widget.onNewAt,
                              onReschedule: widget.onReschedule,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// An event or phone event on the time grid.
class _TimedItem {
  const new(this.start, this.end, {this.occurrence, this.phone});

  final DateTime start;
  final DateTime end;
  final EventOccurrence? occurrence;
  final DeviceEvent? phone;
}

/// Something shown in the all-day strip.
class _AllDayItem {
  const new _({
    this.holiday,
    this.person,
    this.occurrence,
    this.phone,
    this.task,
  });

  factory holiday(Holiday h) => _AllDayItem._(holiday: h);
  factory birthday(Person p) => _AllDayItem._(person: p);
  factory event(EventOccurrence o) => _AllDayItem._(occurrence: o);
  factory phone(DeviceEvent e) => _AllDayItem._(phone: e);
  factory task(Task t) => _AllDayItem._(task: t);

  final Holiday? holiday;
  final Person? person;
  final EventOccurrence? occurrence;
  final DeviceEvent? phone;
  final Task? task;

  String get id =>
      occurrence?.event.id ??
      person?.id ??
      phone?.id ??
      task?.id ??
      'holiday.${holiday!.kind.name}';
}

class _Headers extends StatelessWidget {
  const new({
    required this.days,
    required this.today,
    required this.selected,
    required this.dayOff,
    required this.onTap,
  });

  final List<DateTime> days;
  final DateTime today;
  final DateTime selected;
  final Set<DateTime> dayOff;
  final ValueChanged<DateTime>? onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final scheme = context.colorScheme;
    final accent = context.colors.calendar;
    final names = EventLabels.weekdays(l10n);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          const SizedBox(width: AppSizes.timeGridGutter),
          for (final day in days)
            Expanded(
              child: Semantics(
                button: onTap != null,
                selected: day == selected,
                label: EventLabels.dayTitle(l10n, day),
                excludeSemantics: true,
                child: InkWell(
                  key: TimeGrid.headerKey(day),
                  onTap: onTap == null ? null : () => onTap!(day),
                  borderRadius: BorderRadius.circular(context.shapes.sm),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.xs,
                    ),
                    child: Column(
                      children: [
                        Text(
                          names[day.weekday - 1],
                          maxLines: 1,
                          overflow: TextOverflow.clip,
                          style: context.textTheme.labelSmall?.copyWith(
                            color: day == today
                                ? accent
                                : scheme.onSurfaceVariant,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.xs / 2),
                        AnimatedContainer(
                          duration: AppMotion.fast,
                          width: AppSizes.calendarDayBadge,
                          height: AppSizes.calendarDayBadge,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: day == selected ? scheme.primary : null,
                            border: day == today && day != selected
                                ? Border.all(
                                    color: accent,
                                    width: AppSizes.selectedBorder,
                                  )
                                : null,
                          ),
                          child: Text(
                            '${day.day}',
                            style: context.textTheme.bodyMedium?.copyWith(
                              fontWeight: day == today || day == selected
                                  ? FontWeight.w600
                                  : null,
                              color: day == selected
                                  ? scheme.onPrimary
                                  : day == today
                                  ? accent
                                  : dayOff.contains(day)
                                  ? scheme.error
                                  : scheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _AllDayStrip extends ConsumerWidget {
  const new({required this.days, required this.items, required this.onOpen});

  final List<DateTime> days;
  final Map<DateTime, List<_AllDayItem>> items;
  final ValueChanged<EventOccurrence> onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final scheme = context.colorScheme;
    return ConstrainedBox(
      constraints: const BoxConstraints(
        maxHeight: AppSizes.timeGridAllDayMaxHeight,
      ),
      child: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: AppSizes.timeGridGutter,
                child: Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.xs / 2),
                  child: Text(
                    l10n.eventAllDay,
                    textAlign: TextAlign.center,
                    style: context.textTheme.labelSmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
              for (final day in days)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: AppSpacing.xs / 2,
                    children: [
                      for (final item in items[day]!)
                        _AllDayChip(
                          key: TimeGrid.allDayKey(item.id, day),
                          label: switch (item) {
                            _AllDayItem(holiday: final h?) =>
                              HolidayLabels.name(l10n, h),
                            _AllDayItem(person: final p?) => p.name,
                            _AllDayItem(occurrence: final o?) => o.event.title,
                            _AllDayItem(phone: final e?) => e.title,
                            _AllDayItem(task: final t?) => t.title,
                            _ => '',
                          },
                          color: switch (item) {
                            _AllDayItem(holiday: final h?) =>
                              HolidayLabels.color(context, h),
                            _AllDayItem(person: _?) => context.colors.birthdays,
                            _AllDayItem(occurrence: final o?) =>
                              o.event.color.resolve(context),
                            _AllDayItem(phone: final e?) => Color(
                              e.color ?? scheme.outline.toARGB32(),
                            ),
                            _AllDayItem(task: final t?) =>
                              t.completedAt == null
                                  ? context.colors.tasks
                                  : scheme.outline,
                            _ => scheme.outline,
                          },
                          onTap: switch (item) {
                            _AllDayItem(person: final p?) => () => GoRouter.of(
                              context,
                            ).push(AppRoutes.person(p.id)),
                            _AllDayItem(occurrence: final o?) => () => onOpen(
                              o,
                            ),
                            _AllDayItem(phone: final e?) => () => unawaited(
                              ref.read(deviceCalendarSourceProvider).open(e.id),
                            ),
                            _AllDayItem(task: final t?) => () => GoRouter.of(
                              context,
                            ).push(AppRoutes.task(t.id)),
                            _ => null,
                          },
                        ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AllDayChip extends StatelessWidget {
  const new({
    required this.label,
    required this.color,
    required this.onTap,
    super.key,
  });

  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(context.shapes.sm);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs / 2),
      child: Material(
        color: color.withValues(alpha: AppOpacity.tint),
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xs,
              vertical: AppSpacing.xs / 2,
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.labelSmall?.copyWith(
                color: context.colorScheme.onSurface,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HourLabels extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final style = context.textTheme.labelSmall?.copyWith(
      color: context.colorScheme.onSurfaceVariant,
    );
    return SizedBox(
      width: AppSizes.timeGridGutter,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          for (var hour = 1; hour < 24; hour++)
            Positioned(
              top: hour * AppSizes.timeGridHour,
              left: 0,
              right: AppSpacing.xs,
              child: FractionalTranslation(
                translation: const Offset(0, -0.5),
                child: ExcludeSemantics(
                  child: Text(
                    EventLabels.time(l10n, DateTime(2024, 1, 1, hour)),
                    textAlign: TextAlign.end,
                    style: style,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DayColumn extends StatelessWidget {
  const new({
    required this.day,
    required this.index,
    required this.dayCount,
    required this.dayWidth,
    required this.blocks,
    required this.isToday,
    required this.onOpen,
    required this.onMenu,
    required this.onNewAt,
    required this.onReschedule,
  });

  final DateTime day;
  final int index;
  final int dayCount;
  final double dayWidth;
  final List<TimedBlock<_TimedItem>> blocks;
  final bool isToday;
  final ValueChanged<EventOccurrence> onOpen;
  final void Function(EventOccurrence, Offset) onMenu;
  final void Function(DateTime day, int minute) onNewAt;
  final RescheduleCallback onReschedule;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final line = BorderSide(color: context.colorScheme.outlineVariant);
    const hour = AppSizes.timeGridHour;
    final inner = dayWidth - AppSpacing.xs;
    return DecoratedBox(
      decoration: BoxDecoration(border: Border(left: line)),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            children: [
              for (var h = 0; h < 24; h++)
                Semantics(
                  button: true,
                  label: l10n.calendarNewEventAt(
                    EventLabels.time(l10n, DateTime(2024, 1, 1, h)),
                  ),
                  excludeSemantics: true,
                  child: GestureDetector(
                    key: TimeGrid.slotKey(day, h),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onNewAt(day, h * 60),
                    child: Container(
                      height: hour,
                      decoration: BoxDecoration(
                        border: h == 0 ? null : Border(top: line),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          for (final block in blocks)
            Positioned(
              top: block.startMinute / 60 * hour,
              height: (block.layoutEnd - block.startMinute) / 60 * hour,
              left: inner * block.column / block.columns,
              width: inner / block.columns,
              child: _Block(
                key: switch (block.item.occurrence) {
                  final o? => TimeGrid.blockKey(o),
                  null => null,
                },
                block: block,
                dayIndex: index,
                dayCount: dayCount,
                dayWidth: dayWidth,
                onOpen: onOpen,
                onMenu: onMenu,
                onReschedule: onReschedule,
              ),
            ),
          if (isToday) const _NowLine(),
        ],
      ),
    );
  }
}

class _NowLine extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final now = tz.TZDateTime.from(clock.now(), tz.local);
    final top = (now.hour * 60 + now.minute) / 60 * AppSizes.timeGridHour;
    final color = context.colors.calendar;
    return Positioned(
      top: top - AppSizes.timeGridNowDot / 2,
      left: -AppSizes.timeGridNowDot / 2,
      right: 0,
      height: AppSizes.timeGridNowDot,
      child: IgnorePointer(
        child: Row(
          children: [
            Container(
              width: AppSizes.timeGridNowDot,
              height: AppSizes.timeGridNowDot,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color),
            ),
            Expanded(
              child: Container(height: AppSizes.timeGridNowLine, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

/// One timed item; single events can be dragged and resized.
class _Block extends ConsumerStatefulWidget {
  const new({
    super.key,
    required this.block,
    required this.dayIndex,
    required this.dayCount,
    required this.dayWidth,
    required this.onOpen,
    required this.onMenu,
    required this.onReschedule,
  });

  final TimedBlock<_TimedItem> block;
  final int dayIndex;
  final int dayCount;
  final double dayWidth;
  final ValueChanged<EventOccurrence> onOpen;
  final void Function(EventOccurrence, Offset) onMenu;
  final RescheduleCallback onReschedule;

  @override
  ConsumerState<_Block> createState() => _BlockState();
}

class _BlockState extends ConsumerState<_Block> {
  static const Set<PointerDeviceKind> _mouse = {
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
  };

  Offset _move = Offset.zero;
  double _resize = 0;

  /// Where the pointer went down: drags are measured from here, so the
  /// distance before a drag is recognized is not lost.
  Offset _origin = Offset.zero;
  bool _moving = false;
  bool _resizing = false;

  EventOccurrence? get _occurrence => widget.block.item.occurrence;

  /// Single timed events only: a drag would move a whole series.
  bool get _draggable {
    final o = _occurrence;
    return o != null && o.event.rrule == null && !o.event.allDay;
  }

  bool get _resizable => _draggable && !widget.block.continuesAfter;

  static int _snap(double pixels) {
    final minutes = pixels / AppSizes.timeGridHour * 60;
    return (minutes / TimeGrid.snapMinutes).round() * TimeGrid.snapMinutes;
  }

  int get _minuteDelta => _snap(_move.dy);

  int get _dayDelta => (_move.dx / widget.dayWidth).round().clamp(
    -widget.dayIndex,
    widget.dayCount - 1 - widget.dayIndex,
  );

  int get _resizeDelta {
    final b = widget.block;
    final delta = _snap(_resize);
    // Never shorter than one step.
    final min = b.startMinute + TimeGrid.snapMinutes - b.endMinute;
    return delta < min ? min : delta;
  }

  void _startMove() {
    if (!_draggable) return;
    setState(() {
      _moving = true;
      _move = Offset.zero;
    });
  }

  void _updateMove(Offset offset) {
    if (_moving) setState(() => _move = offset);
  }

  void _endMove() {
    if (!_moving) return;
    final minutes = _minuteDelta;
    final days = _dayDelta;
    setState(() {
      _moving = false;
      _move = Offset.zero;
    });
    if (minutes == 0 && days == 0) return;
    final o = _occurrence!;
    final delta = Duration(days: days, minutes: minutes);
    widget.onReschedule(o, o.start.add(delta), o.end.add(delta));
  }

  void _endResize() {
    if (!_resizing) return;
    final minutes = _resizeDelta;
    setState(() {
      _resizing = false;
      _resize = 0;
    });
    if (minutes == 0) return;
    final o = _occurrence!;
    widget.onReschedule(o, o.start, o.end.add(Duration(minutes: minutes)));
  }

  void _tap() {
    final item = widget.block.item;
    if (item.occurrence case final o?) {
      widget.onOpen(o);
    } else if (item.phone case final e?) {
      unawaited(ref.read(deviceCalendarSourceProvider).open(e.id));
    }
  }

  void _menu(Offset position) {
    if (_occurrence case final o?) widget.onMenu(o, position);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final item = widget.block.item;
    final o = item.occurrence;
    final scheme = context.colorScheme;
    final color = o != null
        ? o.event.color.resolve(context)
        : Color(item.phone!.color ?? scheme.outline.toARGB32());
    final title = o?.event.title ?? item.phone!.title;
    final zone = tz.local;
    final times =
        '${EventLabels.time(l10n, tz.TZDateTime.from(item.start, zone))}'
        ' – ${EventLabels.time(l10n, tz.TZDateTime.from(item.end, zone))}';
    final radius = BorderRadius.circular(context.shapes.sm);
    const hour = AppSizes.timeGridHour;
    final resizePixels = _resizing ? _resizeDelta / 60 * hour : 0.0;

    Widget body = Container(
      margin: const EdgeInsets.only(
        right: AppSpacing.xs / 2,
        bottom: AppSizes.hairline,
      ),
      decoration: BoxDecoration(
        color: Color.alphaBlend(
          color.withValues(alpha: AppOpacity.tint),
          scheme.surface,
        ),
        borderRadius: radius,
        border: Border(
          left: BorderSide(color: color, width: AppSizes.eventColorBar),
        ),
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xs,
        vertical: AppSpacing.xs / 2,
      ),
      child: ClipRect(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: context.textTheme.labelMedium?.copyWith(
                color: scheme.onSurface,
                fontWeight: FontWeight.w600,
              ),
            ),
            Flexible(
              child: Text(
                times,
                maxLines: 1,
                overflow: TextOverflow.clip,
                style: context.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    body = Semantics(
      button: true,
      label: '$title, $times',
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _tap,
        onSecondaryTapDown: (d) => _menu(d.globalPosition),
        onLongPressStart: (d) =>
            _draggable ? _startMove() : _menu(d.globalPosition),
        onLongPressMoveUpdate: (d) => _updateMove(d.offsetFromOrigin),
        onLongPressEnd: (d) {
          if (_moving && _minuteDelta == 0 && _dayDelta == 0) {
            setState(() => _moving = false);
            _menu(d.globalPosition);
          } else {
            _endMove();
          }
        },
        child: body,
      ),
    );

    if (_draggable) {
      body = MouseRegion(
        cursor: _moving
            ? SystemMouseCursors.grabbing
            : SystemMouseCursors.click,
        child: GestureDetector(
          supportedDevices: _mouse,
          onPanDown: (d) => _origin = d.globalPosition,
          onPanStart: (_) => _startMove(),
          onPanUpdate: (d) => _updateMove(d.globalPosition - _origin),
          onPanEnd: (_) => _endMove(),
          onPanCancel: () => setState(() {
            _moving = false;
            _move = Offset.zero;
          }),
          child: body,
        ),
      );
    }

    return Transform.translate(
      offset: _moving
          ? Offset(_dayDelta * widget.dayWidth, _minuteDelta / 60 * hour)
          : Offset.zero,
      child: Opacity(
        opacity: _moving || _resizing ? AppOpacity.dragging : 1,
        child: OverflowBox(
          alignment: Alignment.topCenter,
          maxHeight: double.infinity,
          child: _sized(body, resizePixels),
        ),
      ),
    );
  }

  /// [body] with the resize handle at the bottom, [extra] pixels taller
  /// while the end is being dragged.
  Widget _sized(Widget body, double extra) {
    final height =
        (widget.block.layoutEnd - widget.block.startMinute) /
            60 *
            AppSizes.timeGridHour +
        extra;
    return SizedBox(
      height: height < AppSizes.timeGridResizeHandle
          ? AppSizes.timeGridResizeHandle
          : height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          body,
          if (_resizable)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: AppSizes.timeGridResizeHandle,
              child: MouseRegion(
                cursor: SystemMouseCursors.resizeUpDown,
                child: GestureDetector(
                  key: TimeGrid.resizeKey(_occurrence!),
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragDown: (d) => _origin = d.globalPosition,
                  onVerticalDragStart: (_) => setState(() {
                    _resizing = true;
                    _resize = 0;
                  }),
                  onVerticalDragUpdate: (d) => setState(
                    () => _resize = d.globalPosition.dy - _origin.dy,
                  ),
                  onVerticalDragEnd: (_) => _endResize(),
                  onVerticalDragCancel: () => setState(() {
                    _resizing = false;
                    _resize = 0;
                  }),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
