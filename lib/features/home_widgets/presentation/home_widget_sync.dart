import 'dart:async';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/notifications/notification_bootstrap.dart';
import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:dijital_dunyam/features/birthdays/presentation/people_providers.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_page_providers.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_view.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_labels.dart';
import 'package:dijital_dunyam/features/home_widgets/data/home_widget_bridge.dart';
import 'package:dijital_dunyam/features/home_widgets/domain/home_widget_snapshot.dart';
import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:dijital_dunyam/features/routines/presentation/routines_providers.dart';
import 'package:dijital_dunyam/features/tasks/domain/task.dart';
import 'package:dijital_dunyam/features/tasks/presentation/tasks_providers.dart';
import 'package:intl/intl.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:timezone/timezone.dart' as tz;

part 'home_widget_sync.g.dart';

/// The Today widget's rows: timed events, today's birthdays, then tasks due
/// (first [HomeWidgetSnapshot.maxLines]; the last row says how many more).
List<WidgetLine> todayWidgetLines(
  AppLocalizations l10n, {
  required DateTime today,
  required tz.Location zone,
  required List<EventOccurrence> events,
  required List<Person> people,
  required List<Task> tasks,
}) {
  final lines = <WidgetLine>[
    for (final o in events)
      (
        kind: WidgetLineKind.event,
        text:
            '${EventLabels.occurrenceTime(l10n, o, today, zone)} · '
            '${o.event.title}',
      ),
    for (final b in upcomingBirthdays(people, today))
      if (b.days == 0)
        (
          kind: WidgetLineKind.birthday,
          text: l10n.homeWidgetBirthday(b.person.name),
        ),
    for (final t in tasks)
      if (t.dueDate != null && !t.dueDate!.isAfter(today))
        (kind: WidgetLineKind.task, text: t.title),
  ];
  const max = HomeWidgetSnapshot.maxLines;
  if (lines.length <= max) return lines;
  return [
    ...lines.take(max - 1),
    (
      kind: WidgetLineKind.more,
      text: l10n.homeWidgetMore(lines.length - (max - 1)),
    ),
  ];
}

/// Keeps the home screen widgets in step with the data while the app runs
/// (rows are rewritten shortly after any change). The app listens to it
/// for as long as it runs.
@riverpod
class HomeWidgetSync extends _$HomeWidgetSync {
  static const Duration debounce = Duration(milliseconds: 600);
  Timer? _timer;

  @override
  void build() {
    if (!AppPlatform.supportsHomeWidgets) return;
    ref.onDispose(() => _timer?.cancel());
    final today = _today();
    void changed(Object? _, Object? _) => _schedule();
    ref
      ..listen(routinesProvider, changed)
      ..listen(routineChecksProvider, changed)
      ..listen(peopleProvider, changed)
      ..listen(openTasksProvider, changed)
      ..listen(monthOccurrencesProvider(CalendarView.monthOf(today)), changed);
  }

  static DateTime _today() => CalendarView.dayOf(clock.now(), tz.local);

  void _schedule() {
    _timer?.cancel();
    _timer = Timer(debounce, () => unawaited(publish()));
  }

  /// Writes the current snapshot (no-op until every source has loaded).
  Future<void> publish() async {
    final today = _today();
    final routines = ref.read(routinesProvider).value;
    final checks = ref.read(routineChecksProvider).value;
    final people = ref.read(peopleProvider).value;
    final tasks = ref.read(openTasksProvider).value;
    final byDay = ref
        .read(monthOccurrencesProvider(CalendarView.monthOf(today)))
        .value;
    if (routines == null ||
        checks == null ||
        people == null ||
        tasks == null ||
        byDay == null) {
      return;
    }
    final l10n = appStringsForNotifications();
    await ref
        .read(homeWidgetBridgeProvider)
        .publish(
          snapshotFor(
            l10n,
            today: today,
            zone: tz.local,
            routines: routines,
            checks: checks,
            events: byDay[today] ?? const [],
            people: people,
            tasks: tasks,
          ),
        );
  }

  static HomeWidgetSnapshot snapshotFor(
    AppLocalizations l10n, {
    required DateTime today,
    required tz.Location zone,
    required List<Routine> routines,
    required List<RoutineCheck> checks,
    required List<EventOccurrence> events,
    required List<Person> people,
    required List<Task> tasks,
  }) => HomeWidgetSnapshot(
    date: today,
    todayTitle: DateFormat.MMMMEEEEd(l10n.localeName).format(today),
    todayWeekday: DateFormat.EEEE(l10n.localeName).format(today),
    todayMonth: DateFormat.MMMM(l10n.localeName).format(today),
    todayLines: todayWidgetLines(
      l10n,
      today: today,
      zone: zone,
      events: events,
      people: people,
      tasks: tasks,
    ),
    todayEmpty: l10n.homeWidgetTodayEmpty,
    routinesTitle: l10n.homeWidgetRoutinesTitle,
    routinesEmpty: l10n.homeWidgetRoutinesEmpty,
    routines: HomeWidgetSnapshot.routinesFor(routines, checks, today),
    staleHint: l10n.homeWidgetStale,
    newNoteLabel: l10n.homeWidgetNewNote,
  );
}
