import 'dart:async';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/layout/breakpoints.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:dijital_dunyam/features/calendar/data/calendar_providers.dart';
import 'package:dijital_dunyam/features/calendar/domain/device_calendar.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/calendar/domain/holidays.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_page_providers.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_view.dart';
import 'package:dijital_dunyam/features/calendar/presentation/device_calendar_providers.dart';
import 'package:dijital_dunyam/features/calendar/presentation/device_calendar_widgets.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_actions.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_labels.dart';
import 'package:dijital_dunyam/features/calendar/presentation/holiday_labels.dart';
import 'package:dijital_dunyam/features/calendar/presentation/holiday_providers.dart';
import 'package:dijital_dunyam/features/calendar/presentation/time_grid.dart';
import 'package:dijital_dunyam/features/settings/data/settings_providers.dart';
import 'package:dijital_dunyam/features/tasks/domain/task.dart';
import 'package:dijital_dunyam/features/tasks/presentation/task_tile.dart';
import 'package:dijital_dunyam/features/tasks/presentation/tasks_providers.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

/// Month grid (Monday first, swipeable) + the selected day's agenda, side by
/// side from [Breakpoints.expanded] on; or a week / day [TimeGrid]. The view
/// is remembered on the device; without a stored one wide windows start in
/// the week view. ←/→ and ↑/↓ move the selection.
class CalendarPage extends ConsumerStatefulWidget {
  const new({super.key});

  static const ValueKey<String> monthTitleKey = ValueKey('calendar.month');
  static const ValueKey<String> previousKey = ValueKey('calendar.previous');
  static const ValueKey<String> nextKey = ValueKey('calendar.next');
  static const ValueKey<String> todayKey = ValueKey('calendar.today');
  static const ValueKey<String> holidaysKey = ValueKey('calendar.holidays');
  static const ValueKey<String> newEventKey = ValueKey('calendar.newEvent');
  static const ValueKey<String> agendaAddKey = ValueKey('calendar.agendaAdd');
  static const ValueKey<String> moreKey = ValueKey('calendar.more');

  static ValueKey<String> modeKey(CalendarMode mode) =>
      ValueKey('calendar.mode.${mode.name}');

  static ValueKey<String> dayKey(DateTime day) =>
      ValueKey('calendar.day.${day.toIso8601String().substring(0, 10)}');

  static ValueKey<String> birthdayKey(String personId) =>
      ValueKey('calendar.birthday.$personId');

  static ValueKey<String> entryKey(EventOccurrence o) =>
      ValueKey('calendar.entry.${o.event.id}.${o.start.toIso8601String()}');

  @override
  ConsumerState<CalendarPage> createState() => _CalendarPageState();
}

class _CalendarPageState extends ConsumerState<CalendarPage> {
  /// Page index of [_origin]; earlier pages are lower indices.
  static const int _basePage = 1200;

  /// `null` until the first build picks the default for the window width.
  CalendarMode? _mode;

  /// Whether the user (or the stored setting) chose [_mode].
  bool _modeChosen = false;

  late DateTime _origin;
  late PageController _pages;

  /// First day (month view: first of the month) of the shown page.
  late DateTime _anchor;
  late DateTime _selected;

  DateTime get _today => CalendarView.dayOf(clock.now(), tz.local);

  CalendarMode get _currentMode => _mode ?? CalendarMode.month;

  @override
  void initState() {
    super.initState();
    _selected = _today;
    _origin = CalendarView.pageStart(_currentMode, _selected);
    _anchor = _origin;
    _pages = PageController(initialPage: _basePage);
    unawaited(_loadMode());
  }

  Future<void> _loadMode() async {
    final stored = CalendarMode.parse(
      await ref.read(settingsRepositoryProvider).loadCalendarMode(),
    );
    if (stored == null || !mounted || _modeChosen) return;
    _modeChosen = true;
    _switchTo(stored);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_mode == null) {
      final wide = MediaQuery.sizeOf(context).width >= Breakpoints.expanded;
      _switchTo(wide ? CalendarMode.week : CalendarMode.month);
    }
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  /// Shows [mode] at the selected day (without saving it).
  void _switchTo(CalendarMode mode) {
    if (mode == _mode) return;
    final old = _pages;
    void apply() {
      _mode = mode;
      _origin = CalendarView.pageStart(mode, _selected);
      _anchor = _origin;
      _pages = PageController(initialPage: _basePage);
    }

    if (mounted && _mode != null) {
      setState(apply);
      WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
    } else {
      apply();
      old.dispose();
    }
  }

  void _chooseMode(CalendarMode mode) {
    _modeChosen = true;
    _switchTo(mode);
    unawaited(ref.read(settingsRepositoryProvider).saveCalendarMode(mode.name));
  }

  void _openDay(DateTime day) {
    _selected = day;
    _chooseMode(CalendarMode.day);
  }

  DateTime _pageAt(int page) =>
      CalendarView.addPages(_currentMode, _origin, page - _basePage);

  int _pageOf(DateTime start) =>
      _basePage + CalendarView.pagesBetween(_currentMode, _origin, start);

  void _onPageChanged(int page) {
    final start = _pageAt(page);
    setState(() {
      _anchor = start;
      switch (_currentMode) {
        case CalendarMode.month:
          if (CalendarView.monthOf(_selected) != start) {
            final today = _today;
            _selected = CalendarView.monthOf(today) == start ? today : start;
          }
        case CalendarMode.week:
          if (CalendarView.weekOf(_selected) != start) {
            _selected = CalendarView.addDays(start, _selected.weekday - 1);
          }
        case CalendarMode.day:
          _selected = start;
      }
    });
  }

  void _showPage(int page) {
    _pages.animateToPage(
      page,
      duration: AppMotion.slow,
      curve: AppMotion.standard,
    );
  }

  void _select(DateTime day) {
    setState(() => _selected = day);
    final start = CalendarView.pageStart(_currentMode, day);
    if (start != _anchor) _showPage(_pageOf(start));
  }

  void _moveSelection(int days) =>
      _select(CalendarView.addDays(_selected, days));

  Future<void> _newEvent() async {
    await GoRouter.of(context).push(AppRoutes.newEvent(_selected));
  }

  Future<void> _newEventAt(DateTime day, int minute) async {
    setState(() => _selected = day);
    await GoRouter.of(context).push(AppRoutes.newEvent(day, minute: minute));
  }

  Future<void> _reschedule(EventOccurrence o, DateTime start, DateTime end) =>
      rescheduleEventWithUndo(
        context,
        repository: ref.read(eventRepositoryProvider),
        occurrence: o,
        start: start,
        end: end,
      );

  Future<void> _open(EventOccurrence o) async {
    await GoRouter.of(context)
        .push(AppRoutes.event(o.event.id, occurrence: o.start));
  }

  Future<void> _openMenu(EventOccurrence o, Offset position) async {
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
            title: Text(l10n.eventDelete),
          ),
        ),
      ],
    );
    if (delete != true || !mounted) return;
    await deleteEventWithUndo(
      context,
      repository: ref.read(eventRepositoryProvider),
      event: o.event,
      occurrenceStart: o.start,
    );
  }

  String _modeLabel(CalendarMode mode) => switch (mode) {
    CalendarMode.month => context.l10n.calendarViewMonth,
    CalendarMode.week => context.l10n.calendarViewWeek,
    CalendarMode.day => context.l10n.calendarViewDay,
  };

  static IconData _modeIcon(CalendarMode mode) => switch (mode) {
    CalendarMode.month => Icons.calendar_view_month_outlined,
    CalendarMode.week => Icons.calendar_view_week_outlined,
    CalendarMode.day => Icons.calendar_view_day_outlined,
  };

  Widget _body(BuildContext context, {required bool wide}) {
    final mode = _currentMode;
    if (mode != CalendarMode.month) {
      return PageView.builder(
        key: ValueKey('calendar.pages.${mode.name}'),
        controller: _pages,
        onPageChanged: _onPageChanged,
        itemBuilder: (context, page) => TimeGrid(
          days: CalendarView.pageDays(mode, _pageAt(page)),
          today: _today,
          selected: _selected,
          onOpenDay: _openDay,
          onOpen: _open,
          onMenu: _openMenu,
          onNewAt: _newEventAt,
          onReschedule: _reschedule,
        ),
      );
    }

    final grid = _GridSection(
      key: const ValueKey('calendar.pages.month'),
      pages: _pages,
      monthAt: _pageAt,
      selected: _selected,
      today: _today,
      onPageChanged: _onPageChanged,
      onSelect: _select,
    );
    final agenda = _Agenda(
      day: _selected,
      onOpen: _open,
      onMenu: _openMenu,
      onAdd: _newEvent,
    );
    return wide
        ? Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: grid),
              const VerticalDivider(
                width: AppSizes.hairline,
                thickness: AppSizes.hairline,
              ),
              SizedBox(width: AppSizes.listPaneWidth, child: agenda),
            ],
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height:
                    _GridSection.headerHeight +
                    CalendarView.weeks * AppSizes.calendarCellMinHeight,
                child: grid,
              ),
              const Divider(
                height: AppSizes.hairline,
                thickness: AppSizes.hairline,
              ),
              Expanded(child: agenda),
            ],
          );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= Breakpoints.expanded;
    final roomy = width >= Breakpoints.medium;
    final mode = _currentMode;
    final (previousLabel, nextLabel) = switch (mode) {
      CalendarMode.month => (
        l10n.calendarPreviousMonth,
        l10n.calendarNextMonth,
      ),
      CalendarMode.week => (l10n.calendarPreviousWeek, l10n.calendarNextWeek),
      CalendarMode.day => (l10n.calendarPreviousDay, l10n.calendarNextDay),
    };
    final title = mode == CalendarMode.month
        ? _anchor
        : CalendarView.monthOf(_selected);

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.arrowLeft): () =>
            _moveSelection(-1),
        const SingleActivator(LogicalKeyboardKey.arrowRight): () =>
            _moveSelection(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
            _moveSelection(-7),
        const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
            _moveSelection(7),
      },
      child: PageShortcuts(
        onNew: _newEvent,
        child: Scaffold(
          appBar: AppBar(
            title: Text(
              EventLabels.month(l10n, title),
              key: CalendarPage.monthTitleKey,
            ),
            actions: [
              if (roomy) ...[
                SegmentedButton<CalendarMode>(
                  showSelectedIcon: false,
                  segments: [
                    for (final m in CalendarMode.values)
                      ButtonSegment(
                        value: m,
                        label: Text(
                          _modeLabel(m),
                          key: CalendarPage.modeKey(m),
                        ),
                      ),
                  ],
                  selected: {mode},
                  onSelectionChanged: (s) => _chooseMode(s.single),
                ),
                const SizedBox(width: AppSpacing.sm),
              ],
              IconButton(
                key: CalendarPage.previousKey,
                tooltip: previousLabel,
                icon: const Icon(Icons.chevron_left),
                onPressed: () => _showPage(_pageOf(_anchor) - 1),
              ),
              IconButton(
                key: CalendarPage.nextKey,
                tooltip: nextLabel,
                icon: const Icon(Icons.chevron_right),
                onPressed: () => _showPage(_pageOf(_anchor) + 1),
              ),
              if (roomy)
                IconButton(
                  key: CalendarPage.holidaysKey,
                  tooltip: l10n.holidaysOpen,
                  icon: const Icon(Icons.celebration_outlined),
                  onPressed: () => context.push(AppRoutes.holidays),
                ),
              TextButton(
                key: CalendarPage.todayKey,
                onPressed: () => _select(_today),
                child: Text(l10n.calendarToday),
              ),
              IconButton(
                key: CalendarPage.newEventKey,
                tooltip: l10n.newEvent,
                icon: const Icon(Icons.add),
                onPressed: _newEvent,
              ),
              if (!roomy)
                PopupMenuButton<Object>(
                  key: CalendarPage.moreKey,
                  tooltip: l10n.calendarMore,
                  icon: Icon(_modeIcon(mode)),
                  onSelected: (choice) => choice is CalendarMode
                      ? _chooseMode(choice)
                      : context.push(AppRoutes.holidays),
                  itemBuilder: (context) => [
                    for (final m in CalendarMode.values)
                      CheckedPopupMenuItem(
                        key: CalendarPage.modeKey(m),
                        value: m,
                        checked: m == mode,
                        child: Text(_modeLabel(m)),
                      ),
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      key: CalendarPage.holidaysKey,
                      value: AppRoutes.holidays,
                      child: ListTile(
                        leading: const Icon(Icons.celebration_outlined),
                        title: Text(l10n.holidaysOpen),
                      ),
                    ),
                  ],
                ),
              const SizedBox(width: AppSpacing.sm),
            ],
          ),
          body: _body(context, wide: wide),
        ),
      ),
    );
  }
}

class _GridSection extends StatelessWidget {
  const new({
    super.key,
    required this.pages,
    required this.monthAt,
    required this.selected,
    required this.today,
    required this.onPageChanged,
    required this.onSelect,
  });

  static const double headerHeight = AppSizes.minTapTarget / 2;

  final PageController pages;
  final DateTime Function(int page) monthAt;
  final DateTime selected;
  final DateTime today;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context) {
    final names = EventLabels.weekdays(context.l10n);
    final style = context.textTheme.labelMedium?.copyWith(
      color: context.colorScheme.onSurfaceVariant,
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: headerHeight,
            child: Row(
              children: [
                for (final name in names)
                  Expanded(
                    child: Center(
                      child: ExcludeSemantics(child: Text(name, style: style)),
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: PageView.builder(
              controller: pages,
              onPageChanged: onPageChanged,
              itemBuilder: (context, page) => _MonthGrid(
                month: monthAt(page),
                selected: selected,
                today: today,
                onSelect: onSelect,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthGrid extends ConsumerWidget {
  const new({
    required this.month,
    required this.selected,
    required this.today,
    required this.onSelect,
  });

  final DateTime month;
  final DateTime selected;
  final DateTime today;
  final ValueChanged<DateTime> onSelect;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final byDay = ref.watch(monthOccurrencesProvider(month)).value ?? const {};
    final birthdays =
        ref.watch(monthBirthdaysProvider(month)).value ?? const {};
    final phone = ref.watch(monthDeviceEventsProvider(month)).value ?? const {};
    final holidays = ref.watch(monthHolidaysProvider(month)).value ?? const {};
    final tasks = ref.watch(monthTasksProvider(month)).value ?? const {};
    final birthdayColor = context.colors.birthdays;
    final taskColor = context.colors.tasks;
    final phoneColor = context.colorScheme.outline;
    final days = CalendarView.gridDays(month);
    return Column(
      children: [
        for (var week = 0; week < CalendarView.weeks; week++)
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final day in days.skip(week * 7).take(7))
                  Expanded(
                    child: _DayCell(
                      key: CalendarPage.dayKey(day),
                      day: day,
                      inMonth: day.month == month.month,
                      selected: day == selected,
                      today: day == today,
                      dayOff: (holidays[day] ?? const <Holiday>[]).any(
                        (h) => h.dayOff == DayOff.full,
                      ),
                      dots: [
                        for (final h in holidays[day] ?? const <Holiday>[])
                          HolidayLabels.color(context, h),
                        for (final _ in birthdays[day] ?? const <Person>[])
                          birthdayColor,
                        for (final t in tasks[day] ?? const <Task>[])
                          if (t.completedAt == null) taskColor,
                        for (final o in byDay[day] ?? const <EventOccurrence>[])
                          o.event.color.resolve(context),
                        for (final e in phone[day] ?? const <DeviceEvent>[])
                          Color(e.color ?? phoneColor.toARGB32()),
                      ],
                      onTap: () => onSelect(day),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const new({
    required this.day,
    required this.inMonth,
    required this.selected,
    required this.today,
    required this.dots,
    required this.onTap,
    this.dayOff = false,
    super.key,
  });

  static const int maxDots = 3;

  final DateTime day;
  final bool inMonth;
  final bool selected;
  final bool today;

  /// A public holiday: the number is shown in the holiday color.
  final bool dayOff;

  /// Marker colors: holidays, birthdays, then events.
  final List<Color> dots;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final accent = context.colors.calendar;
    final Color textColor;
    if (selected) {
      textColor = scheme.onPrimary;
    } else if (today) {
      textColor = accent;
    } else if (dayOff && inMonth) {
      textColor = scheme.error;
    } else {
      textColor = inMonth ? scheme.onSurface : scheme.outline;
    }

    return Semantics(
      selected: selected,
      button: true,
      label: EventLabels.dayTitle(context.l10n, day),
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(context.shapes.sm),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedContainer(
              duration: AppMotion.fast,
              width: AppSizes.calendarDayBadge,
              height: AppSizes.calendarDayBadge,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? scheme.primary : null,
                border: today && !selected
                    ? Border.all(color: accent, width: AppSizes.selectedBorder)
                    : null,
              ),
              child: Text(
                '${day.day}',
                style: context.textTheme.bodyMedium?.copyWith(
                  color: textColor,
                  fontWeight: today || selected ? FontWeight.w600 : null,
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.xs),
            SizedBox(
              height: AppSizes.eventDot,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: AppSpacing.xs / 2,
                children: [
                  for (final color in dots.take(maxDots))
                    Container(
                      width: AppSizes.eventDot,
                      height: AppSizes.eventDot,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: color,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Agenda extends ConsumerWidget {
  const new({
    required this.day,
    required this.onOpen,
    required this.onMenu,
    required this.onAdd,
  });

  final DateTime day;
  final ValueChanged<EventOccurrence> onOpen;
  final void Function(EventOccurrence, Offset) onMenu;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final async = ref.watch(
      monthOccurrencesProvider(CalendarView.monthOf(day)),
    );
    final list = async.value?[day] ?? const <EventOccurrence>[];
    final people =
        ref
            .watch(monthBirthdaysProvider(CalendarView.monthOf(day)))
            .value?[day] ??
        const <Person>[];
    final phone =
        ref
            .watch(monthDeviceEventsProvider(CalendarView.monthOf(day)))
            .value?[day] ??
        const <DeviceEvent>[];
    final holidays =
        ref
            .watch(monthHolidaysProvider(CalendarView.monthOf(day)))
            .value?[day] ??
        const <Holiday>[];
    final tasks =
        ref.watch(monthTasksProvider(CalendarView.monthOf(day))).value?[day] ??
        const <Task>[];
    final today = CalendarView.dayOf(clock.now(), tz.local);

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Text(
        EventLabels.dayTitle(l10n, day),
        style: context.textTheme.titleMedium,
      ),
    );

    if (!async.hasValue) {
      return Column(children: [header, const DeviceCalendarPrompt()]);
    }
    if (list.isEmpty && people.isEmpty && phone.isEmpty && tasks.isEmpty) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          header,
          const DeviceCalendarPrompt(),
          for (final h in holidays) HolidayTile(holiday: h),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
            child: Text(
              l10n.calendarDayEmpty,
              style: context.textTheme.bodyMedium?.copyWith(
                color: context.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.sm),
            child: TextButton.icon(
              key: CalendarPage.agendaAddKey,
              onPressed: onAdd,
              icon: const Icon(Icons.add),
              label: Text(l10n.calendarAddEvent),
            ),
          ),
        ],
      );
    }

    final zone = tz.local;
    return Scrollbar(
      child: ListView(
        padding: const EdgeInsets.only(bottom: AppSpacing.xxxl * 2),
        children: [
          header,
          const DeviceCalendarPrompt(),
          for (final h in holidays) HolidayTile(holiday: h),
          for (final person in people)
            ListTile(
              key: CalendarPage.birthdayKey(person.id),
              leading: Icon(
                Icons.cake_outlined,
                color: context.colors.birthdays,
              ),
              minLeadingWidth: AppSizes.iconMd,
              title: Text(
                person.name,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(switch (Birthdays.ageOn(person, day)) {
                final age? => l10n.calendarBirthdayAge(age),
                null => l10n.calendarBirthday,
              }),
              onTap: () =>
                  GoRouter.of(context).push(AppRoutes.person(person.id)),
            ),
          for (final t in tasks)
            TaskTile(task: t, today: today, showDue: false),
          for (final o in list)
            _AgendaTile(
              key: CalendarPage.entryKey(o),
              occurrence: o,
              subtitle: EventLabels.occurrenceTime(l10n, o, day, zone),
              onTap: () => onOpen(o),
              onMenu: (position) => onMenu(o, position),
            ),
          for (final e in phone) DeviceEventTile(event: e, day: day),
        ],
      ),
    );
  }
}

class _AgendaTile extends StatelessWidget {
  const new({
    required this.occurrence,
    required this.subtitle,
    required this.onTap,
    required this.onMenu,
    super.key,
  });

  final EventOccurrence occurrence;
  final String subtitle;
  final VoidCallback onTap;
  final ValueChanged<Offset> onMenu;

  @override
  Widget build(BuildContext context) {
    final event = occurrence.event;
    return GestureDetector(
      onSecondaryTapDown: (d) => onMenu(d.globalPosition),
      onLongPressStart: (d) => onMenu(d.globalPosition),
      child: ListTile(
        onTap: onTap,
        leading: Container(
          width: AppSizes.eventColorBar,
          height: AppSizes.iconLg,
          decoration: BoxDecoration(
            color: event.color.resolve(context),
            borderRadius: BorderRadius.circular(AppRadius.full),
          ),
        ),
        minLeadingWidth: AppSizes.eventColorBar,
        title: Text(event.title, maxLines: 2, overflow: TextOverflow.ellipsis),
        subtitle: Text(subtitle),
        trailing: event.rrule == null
            ? null
            : Icon(
                Icons.repeat,
                size: AppSizes.iconSm,
                color: context.colorScheme.onSurfaceVariant,
              ),
      ),
    );
  }
}
