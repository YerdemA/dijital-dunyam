import 'dart:async';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/empty_state.dart';
import 'package:dijital_dunyam/core/widgets/search_button.dart';
import 'package:dijital_dunyam/features/birthdays/presentation/people_providers.dart';
import 'package:dijital_dunyam/features/birthdays/presentation/person_labels.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/calendar/domain/holidays.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_page_providers.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_view.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_labels.dart';
import 'package:dijital_dunyam/features/calendar/presentation/holiday_labels.dart';
import 'package:dijital_dunyam/features/calendar/presentation/holiday_providers.dart';
import 'package:dijital_dunyam/features/notes/domain/note.dart';
import 'package:dijital_dunyam/features/notes/presentation/note_preview.dart';
import 'package:dijital_dunyam/features/routines/data/routines_providers.dart';
import 'package:dijital_dunyam/features/routines/presentation/routine_labels.dart';
import 'package:dijital_dunyam/features/routines/presentation/routines_providers.dart';
import 'package:dijital_dunyam/features/routines/presentation/widgets/routine_check_button.dart';
import 'package:dijital_dunyam/features/tables/data/tables_providers.dart';
import 'package:dijital_dunyam/features/tables/domain/grid.dart';
import 'package:dijital_dunyam/features/tables/presentation/grid_labels.dart';
import 'package:dijital_dunyam/features/tables/presentation/tables_providers.dart';
import 'package:dijital_dunyam/features/tasks/domain/task.dart';
import 'package:dijital_dunyam/features/tasks/presentation/task_tile.dart';
import 'package:dijital_dunyam/features/tasks/presentation/tasks_providers.dart';
import 'package:dijital_dunyam/features/today/presentation/today_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

/// The home tab: today's routines (check them off here), tasks due today or
/// earlier, today's events, birthdays of the coming week and pinned notes.
/// Empty sections are hidden.
class TodayPage extends ConsumerWidget {
  const new({super.key});

  static const ValueKey<String> addRoutineKey = ValueKey('today.addRoutine');
  static const ValueKey<String> addEventKey = ValueKey('today.addEvent');
  static const ValueKey<String> progressKey = ValueKey('today.progress');
  static const ValueKey<String> routinesKey = ValueKey('today.routines');
  static const ValueKey<String> eventsKey = ValueKey('today.events');
  static const ValueKey<String> tasksKey = ValueKey('today.tasks');
  static const ValueKey<String> moreTasksKey = ValueKey('today.moreTasks');

  /// Tasks listed on Today; the rest are behind "+N görev daha".
  static const int maxTasks = 5;
  static const ValueKey<String> birthdaysKey = ValueKey('today.birthdays');
  static const ValueKey<String> notesKey = ValueKey('today.notes');
  static ValueKey<String> routineKey(String id) =>
      ValueKey('today.routine.$id');
  static ValueKey<String> checkKey(String id, int slot) =>
      ValueKey('today.check.$id.$slot');
  static ValueKey<String> eventKey(EventOccurrence o) =>
      ValueKey('today.event.${o.event.id}.${o.start.toIso8601String()}');
  static ValueKey<String> personKey(String id) => ValueKey('today.person.$id');
  static ValueKey<String> noteKey(String id) => ValueKey('today.note.$id');
  static const ValueKey<String> holidayKey = ValueKey('today.holiday');
  static ValueKey<String> tableKey(String id) => ValueKey('today.table.$id');
  static ValueKey<String> tableCellKey(String rowId, String columnId) =>
      ValueKey('today.tableCell.$rowId.$columnId');

  void _open(BuildContext context, String location) =>
      unawaited(GoRouter.of(context).push(location));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final zone = tz.local;
    final today = CalendarView.dayOf(clock.now(), zone);
    final routines = ref.watch(routinesProvider);
    final checks = ref.watch(routineChecksProvider);
    final events = ref.watch(
      monthOccurrencesProvider(CalendarView.monthOf(today)),
    );
    final people = ref.watch(peopleProvider);
    final notes = ref.watch(pinnedNotesProvider);
    final dueTasks = [
      for (final t in ref.watch(openTasksProvider).value ?? const <Task>[])
        if (t.dueDate != null && !t.dueDate!.isAfter(today)) t,
    ];
    // Tables that list today's row / column here (Faz 10.4).
    final todayTables = [
      for (final g in ref.watch(gridsProvider).value ?? const <Grid>[])
        if (g.style.showOnToday)
          if (GridTemplates.todayLine(l10n, g, today) case final line?)
            (grid: g, axis: line.axis, line: line.line),
    ];
    final holidays =
        ref
            .watch(monthHolidaysProvider(CalendarView.monthOf(today)))
            .value?[today] ??
        const <Holiday>[];

    final Widget body;
    switch ((routines, checks, events, people, notes)) {
      case (
        AsyncData(value: final routineList),
        AsyncData(value: final checkList),
        AsyncData(value: final byDay),
        AsyncData(value: final personList),
        AsyncData(value: final pinned),
      ):
        final due = routinesOn(routineList, checkList, today).due;
        final occurrences = byDay[today] ?? const <EventOccurrence>[];
        final birthdays = birthdaysAhead(personList, today);
        final repo = ref.read(routineRepositoryProvider);

        final routineSection = due.isEmpty
            ? null
            : _RoutinesSection(
                entries: due,
                onOpen: (id) => _open(context, AppRoutes.routine(id)),
                onToggle: (id, slot, {required done}) =>
                    unawaited(repo.setDone(id, today, slot, done: done)),
              );
        final taskSection = dueTasks.isEmpty
            ? null
            : _Section(
                key: tasksKey,
                icon: Icons.task_alt,
                title: l10n.todayTasksTitle,
                accent: context.colors.tasks,
                children: [
                  for (final t in dueTasks.take(maxTasks))
                    TaskTile(task: t, today: today),
                  if (dueTasks.length > maxTasks)
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: TextButton(
                        key: moreTasksKey,
                        onPressed: () => context.go(AppRoutes.tasks),
                        child: Text(
                          l10n.todayTasksMore(dueTasks.length - maxTasks),
                        ),
                      ),
                    ),
                ],
              );
        final eventSection = occurrences.isEmpty
            ? null
            : _Section(
                key: eventsKey,
                icon: Icons.event_outlined,
                title: l10n.todayEvents,
                accent: context.colors.calendar,
                children: [
                  for (final o in occurrences)
                    _EventTile(
                      key: eventKey(o),
                      occurrence: o,
                      subtitle: EventLabels.occurrenceTime(
                        l10n,
                        o,
                        today,
                        zone,
                      ),
                      onTap: () => _open(
                        context,
                        AppRoutes.event(o.event.id, occurrence: o.start),
                      ),
                    ),
                ],
              );
        final birthdaySection = birthdays.isEmpty
            ? null
            : _Section(
                key: birthdaysKey,
                icon: Icons.cake_outlined,
                title: l10n.todayBirthdays,
                accent: context.colors.birthdays,
                children: [
                  for (final b in birthdays)
                    _BirthdayTile(
                      key: personKey(b.person.id),
                      entry: b,
                      onTap: () =>
                          _open(context, AppRoutes.person(b.person.id)),
                    ),
                ],
              );
        final noteSection = pinned.isEmpty
            ? null
            : _Section(
                key: notesKey,
                icon: Icons.push_pin_outlined,
                title: l10n.todayPinnedNotes,
                accent: context.colors.notes,
                children: [
                  for (final n in pinned)
                    _NoteTile(
                      key: noteKey(n.id),
                      note: n,
                      onTap: () => _open(context, AppRoutes.note(n.id)),
                    ),
                ],
              );

        final left = [
          ?routineSection,
          ?taskSection,
          ?eventSection,
          for (final t in todayTables)
            _TableSection(
              key: tableKey(t.grid.id),
              grid: t.grid,
              axis: t.axis,
              line: t.line,
              onOpen: () => _open(context, AppRoutes.table(t.grid.id)),
            ),
        ];
        final right = [?birthdaySection, ?noteSection];
        final holidayLine = holidays.isEmpty
            ? null
            : _HolidayLine(key: holidayKey, holidays: holidays);
        body = left.isEmpty && right.isEmpty
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (holidayLine != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.sm,
                        AppSpacing.lg,
                        0,
                      ),
                      child: holidayLine,
                    ),
                  Expanded(
                    child: EmptyState(
                      icon: Icons.wb_sunny_outlined,
                      message: l10n.emptyTodayMessage,
                      accentColor: context.colorScheme.primary,
                      actionLabel: l10n.todayAddRoutine,
                      actionKey: addRoutineKey,
                      onAction: () => _open(context, AppRoutes.newRoutine),
                      secondaryActionLabel: l10n.calendarAddEvent,
                      secondaryActionKey: addEventKey,
                      onSecondaryAction: () =>
                          _open(context, AppRoutes.newEvent(today)),
                    ),
                  ),
                ],
              )
            : _TodayLayout(
                today: today,
                holiday: holidayLine,
                left: left,
                right: right,
              );
      case (AsyncError(:final error), _, _, _, _) ||
          (_, AsyncError(:final error), _, _, _) ||
          (_, _, AsyncError(:final error), _, _) ||
          (_, _, _, AsyncError(:final error), _) ||
          (_, _, _, _, AsyncError(:final error)):
        body = Center(child: Text('$error'));
      case _:
        body = const SizedBox.shrink();
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.navToday),
        actions: [
          const SearchButton(),
          IconButton(
            tooltip: l10n.settingsTitle,
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => context.push(AppRoutes.settings),
          ),
        ],
      ),
      body: body,
    );
  }
}

/// Date heading, then the sections: one column, or two on wide windows
/// (routines + events | birthdays + notes).
class _TodayLayout extends StatelessWidget {
  const new({
    required this.today,
    required this.left,
    required this.right,
    this.holiday,
  });

  final DateTime today;

  /// "Bugün: Cumhuriyet Bayramı" under the date.
  final Widget? holiday;
  final List<Widget> left;
  final List<Widget> right;

  @override
  Widget build(BuildContext context) {
    final heading = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.xs,
        0,
        AppSpacing.xs,
        AppSpacing.lg,
      ),
      child: Text(
        EventLabels.dayTitle(context.l10n, today),
        style: context.textTheme.headlineSmall,
      ),
    );
    Widget column(List<Widget> sections) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: AppSpacing.lg,
      children: sections,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final twoColumns =
            left.isNotEmpty &&
            right.isNotEmpty &&
            constraints.maxWidth >= AppSizes.todayTwoColumnMinWidth;
        return Scrollbar(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.xxxl * 2,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: twoColumns
                      ? AppSizes.editorMaxWidth * 2
                      : AppSizes.editorMaxWidth,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    heading,
                    if (holiday case final line?)
                      Padding(
                        padding: const EdgeInsets.only(bottom: AppSpacing.lg),
                        child: line,
                      ),
                    if (twoColumns)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: AppSpacing.lg,
                        children: [
                          Expanded(child: column(left)),
                          Expanded(child: column(right)),
                        ],
                      )
                    else
                      column([...left, ...right]),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A card with an icon + title header and its rows.
class _Section extends StatelessWidget {
  const new({
    required this.icon,
    required this.title,
    required this.accent,
    required this.children,
    this.trailing,
    super.key,
  });

  final IconData icon;
  final String title;
  final Color accent;
  final List<Widget> children;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.lg,
                AppSpacing.xs,
                AppSpacing.lg,
                AppSpacing.xs,
              ),
              child: Row(
                spacing: AppSpacing.sm,
                children: [
                  Icon(icon, size: AppSizes.iconSm, color: accent),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(title, style: context.textTheme.titleSmall),
                    ),
                  ),
                  ?trailing,
                ],
              ),
            ),
            ...children,
          ],
        ),
      ),
    );
  }
}

/// Today's row or column of a day-based table: the other lines' cells
/// (tick boxes can be ticked here), empty ones left out.
class _TableSection extends ConsumerWidget {
  const new({
    required this.grid,
    required this.axis,
    required this.line,
    required this.onOpen,
    super.key,
  });

  final Grid grid;
  final GridAxis axis;
  final GridLine line;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final cells =
        ref.watch(gridCellsProvider(grid.id)).value ??
        const <(String, String), GridCell>{};
    final others = axis == GridAxis.column ? grid.rows : grid.shownColumns;
    final tiles = <Widget>[];
    for (final other in others) {
      final (row, column) = axis == GridAxis.column
          ? (other, line)
          : (line, other);
      final cell = cells[(row.id, column.id)];
      final tag = grid.tag(cell?.tagId);
      final summary = [
        ?cell?.emoji,
        if (cell?.text case final t? when t.isNotEmpty) t,
        ?tag?.label,
      ].join(' ');
      final key = TodayPage.tableCellKey(row.id, column.id);
      final checkbox =
          cell?.checked != null || column.type == GridCellType.checkbox;
      if (checkbox) {
        tiles.add(
          CheckboxListTile(
            key: key,
            controlAffinity: ListTileControlAffinity.leading,
            activeColor: context.colors.tables,
            value: cell?.checked ?? false,
            title: Text(other.label),
            subtitle: summary.isEmpty ? null : Text(summary),
            onChanged: (_) => unawaited(
              ref
                  .read(gridRepositoryProvider)
                  .toggleCheck(grid.id, row.id, column.id),
            ),
          ),
        );
      } else if (summary.isNotEmpty) {
        tiles.add(
          ListTile(
            key: key,
            onTap: onOpen,
            title: Text(summary, maxLines: 2, overflow: TextOverflow.ellipsis),
            subtitle: Text(other.label),
          ),
        );
      }
    }
    return _Section(
      icon: grid.kind.icon,
      title: grid.name,
      accent: context.colors.tables,
      trailing: IconButton(
        tooltip: l10n.todayOpenTable,
        icon: const Icon(Icons.open_in_new),
        onPressed: onOpen,
      ),
      children: tiles.isEmpty
          ? [
              ListTile(
                onTap: onOpen,
                title: Text(
                  l10n.todayTableEmpty,
                  style: context.textTheme.bodyMedium?.copyWith(
                    color: context.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ]
          : tiles,
    );
  }
}

class _RoutinesSection extends StatelessWidget {
  const new({
    required this.entries,
    required this.onOpen,
    required this.onToggle,
  });

  final List<RoutineDayEntry> entries;
  final ValueChanged<String> onOpen;
  final void Function(String id, int slot, {required bool done}) onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final slots = [for (final e in entries) ...e.slots];
    final done = slots.where((s) => s.done).length;
    final accent = context.colors.routines;
    return _Section(
      key: TodayPage.routinesKey,
      icon: Icons.check_circle_outline,
      title: l10n.todayRoutines,
      accent: accent,
      trailing: Text(
        l10n.routinesProgress(done, slots.length),
        key: TodayPage.progressKey,
        style: context.textTheme.labelLarge?.copyWith(color: accent),
      ),
      children: [
        for (final e in entries)
          _RoutineTile(
            key: TodayPage.routineKey(e.routine.id),
            entry: e,
            onTap: () => onOpen(e.routine.id),
            onToggle: (slot, {required done}) =>
                onToggle(e.routine.id, slot, done: done),
          ),
      ],
    );
  }
}

class _RoutineTile extends StatelessWidget {
  const new({
    required this.entry,
    required this.onTap,
    required this.onToggle,
    super.key,
  });

  final RoutineDayEntry entry;
  final VoidCallback onTap;
  final void Function(int slot, {required bool done}) onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final routine = entry.routine;
    final color = routine.color.resolve(context);
    final single = entry.slots.length == 1;
    final allDone = entry.slots.every((s) => s.done);

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              spacing: AppSpacing.md,
              children: [
                CircleAvatar(
                  backgroundColor: color.withValues(alpha: 0.15),
                  foregroundColor: color,
                  child: Icon(routine.icon.data),
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        routine.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.bodyLarge?.copyWith(
                          decoration: allDone
                              ? TextDecoration.lineThrough
                              : null,
                          color: allDone
                              ? context.colorScheme.onSurfaceVariant
                              : null,
                        ),
                      ),
                      Text(
                        RoutineLabels.summary(l10n, routine),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.textTheme.bodySmall?.copyWith(
                          color: context.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (single)
                  RoutineCheckButton(
                    key: TodayPage.checkKey(
                      routine.id,
                      entry.slots.single.slot,
                    ),
                    name: routine.name,
                    done: entry.slots.single.done,
                    color: color,
                    onChanged: (done) =>
                        onToggle(entry.slots.single.slot, done: done),
                  ),
              ],
            ),
            if (!single)
              Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.sm,
                  right: AppSpacing.sm,
                ),
                child: RoutineSlotChips(
                  name: routine.name,
                  slots: entry.slots,
                  color: color,
                  keyOf: (slot) => TodayPage.checkKey(routine.id, slot),
                  onToggle: onToggle,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  const new({
    required this.occurrence,
    required this.subtitle,
    required this.onTap,
    super.key,
  });

  final EventOccurrence occurrence;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final event = occurrence.event;
    return ListTile(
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
    );
  }
}

class _BirthdayTile extends StatelessWidget {
  const new({required this.entry, required this.onTap, super.key});

  final UpcomingBirthday entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final accent = context.colors.birthdays;
    final person = entry.person;
    final isToday = entry.days == 0;
    return ListTile(
      onTap: onTap,
      leading: CircleAvatar(
        backgroundColor: accent.withValues(alpha: 0.15),
        foregroundColor: accent,
        child: isToday
            ? const Icon(Icons.cake)
            : Text(person.name.characters.first.toUpperCase()),
      ),
      title: Text(person.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: Text(
        PersonLabels.upcoming(l10n, person, entry.date, today: isToday),
      ),
      trailing: Text(
        PersonLabels.countdown(l10n, entry.days),
        style: context.textTheme.labelLarge?.copyWith(
          color: isToday ? accent : context.colorScheme.onSurfaceVariant,
          fontWeight: isToday ? FontWeight.w600 : null,
        ),
      ),
    );
  }
}

class _NoteTile extends StatelessWidget {
  const new({required this.note, required this.onTap, super.key});

  final Note note;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final preview = notePreview(note);
    return ListTile(
      onTap: onTap,
      leading: Icon(
        note.kind == NoteKind.checklist
            ? Icons.checklist
            : Icons.sticky_note_2_outlined,
        color: context.colors.notes,
      ),
      title: Text(
        preview.heading ?? context.l10n.noteUntitled,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: preview.detail == null
          ? null
          : Text(preview.detail!, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}

/// Today's holidays: "Bugün: Cumhuriyet Bayramı" with what it means.
class _HolidayLine extends StatelessWidget {
  const new({required this.holidays, super.key});

  final List<Holiday> holidays;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final first = holidays.first;
    return Row(
      spacing: AppSpacing.sm,
      children: [
        Icon(
          HolidayLabels.icon(first),
          color: HolidayLabels.color(context, first),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                l10n.todayHoliday(
                  holidays.map((h) => HolidayLabels.name(l10n, h)).join(', '),
                ),
                style: context.textTheme.titleMedium,
              ),
              Text(
                HolidayLabels.detail(l10n, first),
                style: context.textTheme.bodySmall?.copyWith(
                  color: context.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
