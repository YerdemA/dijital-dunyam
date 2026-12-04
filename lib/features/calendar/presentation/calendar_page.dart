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
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

/// Month grid (Monday first, swipeable) + the selected day's agenda; side by
/// side from [Breakpoints.expanded] on. ←/→ and ↑/↓ move the selection.
class CalendarPage extends ConsumerStatefulWidget {
  const new({super.key});

  static const ValueKey<String> monthTitleKey = ValueKey('calendar.month');
  static const ValueKey<String> previousKey = ValueKey('calendar.previous');
  static const ValueKey<String> nextKey = ValueKey('calendar.next');
  static const ValueKey<String> todayKey = ValueKey('calendar.today');
  static const ValueKey<String> holidaysKey = ValueKey('calendar.holidays');
  static const ValueKey<String> newEventKey = ValueKey('calendar.newEvent');
  static const ValueKey<String> agendaAddKey = ValueKey('calendar.agendaAdd');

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
  /// Page index of [_origin]; months before it are lower indices.
  static const int _basePage = 1200;

  late final DateTime _origin;
  late final PageController _pages;
  late DateTime _month;
  late DateTime _selected;

  DateTime get _today => CalendarView.dayOf(clock.now(), tz.local);

  @override
  void initState() {
    super.initState();
    _selected = _today;
    _origin = CalendarView.monthOf(_selected);
    _month = _origin;
    _pages = PageController(initialPage: _basePage);
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  DateTime _monthAt(int page) =>
      CalendarView.addMonths(_origin, page - _basePage);

  int _pageOf(DateTime month) =>
      _basePage + CalendarView.monthsBetween(_origin, month);

  void _onPageChanged(int page) {
    final month = _monthAt(page);
    setState(() {
      _month = month;
      if (CalendarView.monthOf(_selected) != month) {
        final today = _today;
        _selected = CalendarView.monthOf(today) == month ? today : month;
      }
    });
  }

  void _showMonth(int page) {
    _pages.animateToPage(
      page,
      duration: AppMotion.slow,
      curve: AppMotion.standard,
    );
  }

  void _select(DateTime day) {
    setState(() => _selected = day);
    final month = CalendarView.monthOf(day);
    if (month != _month) _showMonth(_pageOf(month));
  }

  void _moveSelection(int days) =>
      _select(CalendarView.addDays(_selected, days));

  Future<void> _newEvent() async {
    await GoRouter.of(context).push(AppRoutes.newEvent(_selected));
  }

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

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.expanded;

    final grid = _GridSection(
      pages: _pages,
      monthAt: _monthAt,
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
              EventLabels.month(l10n, _month),
              key: CalendarPage.monthTitleKey,
            ),
            actions: [
              IconButton(
                key: CalendarPage.previousKey,
                tooltip: l10n.calendarPreviousMonth,
                icon: const Icon(Icons.chevron_left),
                onPressed: () => _showMonth(_pageOf(_month) - 1),
              ),
              IconButton(
                key: CalendarPage.nextKey,
                tooltip: l10n.calendarNextMonth,
                icon: const Icon(Icons.chevron_right),
                onPressed: () => _showMonth(_pageOf(_month) + 1),
              ),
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
              const SizedBox(width: AppSpacing.sm),
            ],
          ),
          body: wide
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
                ),
        ),
      ),
    );
  }
}

class _GridSection extends StatelessWidget {
  const new({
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
    final birthdayColor = context.colors.birthdays;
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
    if (list.isEmpty && people.isEmpty && phone.isEmpty) {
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
