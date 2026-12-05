import 'package:dijital_dunyam/features/routines/domain/routine.dart';

/// One routine row of the routines widget.
typedef WidgetRoutine = ({
  String id,
  String name,
  int doneSlots,
  int totalSlots,

  /// Slot a tap marks done (the first open one), or unmarks (the last one)
  /// when all are done.
  int tapSlot,
  bool done,
});

/// What a line of the "Bugün" widget is (its dot color on the widget).
enum WidgetLineKind { event, birthday, task, more }

/// One line of the "Bugün" widget.
typedef WidgetLine = ({WidgetLineKind kind, String text});

/// What the home screen widgets show. Keys are read by the Android widget
/// providers (`TodayWidgetProvider.kt`, `RoutinesWidgetProvider.kt`):
/// keep them in step.
class HomeWidgetSnapshot {
  const new({
    required this.date,
    required this.todayTitle,
    required this.todayWeekday,
    required this.todayMonth,
    required this.todayLines,
    required this.todayEmpty,
    required this.routinesTitle,
    required this.routinesEmpty,
    required this.routines,
    required this.staleHint,
    required this.newNoteLabel,
  });

  /// Rows the widgets have room for.
  static const int maxLines = 4;

  /// The floating day (UTC midnight) the data is for.
  final DateTime date;

  /// The whole date (spoken by screen readers).
  final String todayTitle;

  /// Shown next to the big day number: "Cumartesi", "Aralık".
  final String todayWeekday;
  final String todayMonth;
  final List<WidgetLine> todayLines;
  final String todayEmpty;
  final String routinesTitle;
  final String routinesEmpty;
  final List<WidgetRoutine> routines;

  /// Shown instead of the rows when the day has changed since [date].
  final String staleHint;
  final String newNoteLabel;

  static String dayKey(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  /// Data for `HomeWidget.saveWidgetData` (only strings, ints and bools).
  Map<String, Object> toData() => {
    'date': dayKey(date),
    'staleHint': staleHint,
    'newNoteLabel': newNoteLabel,
    'today.title': todayTitle,
    'today.day': '${date.day}',
    'today.weekday': todayWeekday,
    'today.month': todayMonth,
    'today.empty': todayEmpty,
    'today.count': todayLines.length,
    for (var i = 0; i < maxLines; i++)
      'today.line$i': i < todayLines.length ? todayLines[i].text : '',
    for (var i = 0; i < maxLines; i++)
      'today.line$i.kind': i < todayLines.length ? todayLines[i].kind.name : '',
    'routines.title': routinesTitle,
    'routines.empty': routinesEmpty,
    ...routineData(routines, date),
  };

  /// The routine rows alone (a tap on the widget rewrites only these).
  static Map<String, Object> routineData(
    List<WidgetRoutine> routines,
    DateTime day,
  ) => {
    'routines.count': routines.length,
    'routines.done': routines.where((r) => r.done).length,
    for (var i = 0; i < maxLines; i++) ...{
      'routine$i.name': i < routines.length ? routines[i].name : '',
      'routine$i.progress': i < routines.length && routines[i].totalSlots > 1
          ? '${routines[i].doneSlots}/${routines[i].totalSlots}'
          : '',
      'routine$i.done': i < routines.length && routines[i].done,
      'routine$i.uri': i < routines.length
          ? toggleUri(routines[i], day).toString()
          : '',
    },
  };

  /// Background link of a routine row tap.
  static Uri toggleUri(WidgetRoutine r, DateTime day) => Uri(
    scheme: HomeWidgetLinks.scheme,
    host: HomeWidgetLinks.toggleRoutine,
    queryParameters: {
      'id': r.id,
      'slot': '${r.tapSlot}',
      'done': r.done ? '0' : '1',
      'day': dayKey(day),
    },
  );

  /// Rows for the routines due on [today] (first [maxLines]).
  static List<WidgetRoutine> routinesFor(
    List<Routine> routines,
    List<RoutineCheck> checks,
    DateTime today,
  ) {
    final rows = <WidgetRoutine>[];
    for (final r in routines) {
      if (!RoutineSchedule.isDue(r, today)) continue;
      final doneToday =
          RoutineSchedule.doneByDay(r.id, checks)[today] ?? const <int>{};
      final slots = RoutineSchedule.slots(r);
      final complete = RoutineSchedule.isComplete(r, doneToday);
      final open = [
        for (final s in slots)
          if (!doneToday.contains(s)) s,
      ];
      final done = [
        for (final s in slots)
          if (doneToday.contains(s)) s,
      ];
      rows.add((
        id: r.id,
        name: r.name,
        doneSlots: complete ? slots.length : done.length,
        totalSlots: slots.length,
        tapSlot: complete
            ? (done.isEmpty ? slots.last : done.last)
            : open.first,
        done: complete,
      ));
    }
    int firstTime(String id) {
      final r = routines.firstWhere((r) => r.id == id);
      return r.times.isEmpty ? RoutineSchedule.minutesPerDay : r.times.first;
    }

    rows.sort((a, b) {
      final t = firstTime(a.id).compareTo(firstTime(b.id));
      return t != 0 ? t : a.name.toLowerCase().compareTo(b.name.toLowerCase());
    });
    return rows.take(maxLines).toList();
  }
}

/// Links the widgets send to the app.
abstract final class HomeWidgetLinks {
  static const String scheme = 'sebbo';

  /// Background: marks a routine slot (`?id&slot&done&day`).
  static const String toggleRoutine = 'routine-toggle';

  /// Opens the app at a page: `sebbo://open/<page>`.
  static const String open = 'open';
  static const String today = 'today';
  static const String routines = 'routines';
  static const String newNote = 'new-note';

  /// The page an `open` link asks for, or `null` for anything else.
  static String? pageOf(Uri? uri) {
    if (uri == null || uri.scheme != scheme || uri.host != open) return null;
    final segments = uri.pathSegments;
    return segments.isEmpty ? null : segments.first;
  }

  /// A routine toggle from [uri], or `null` when it is not one.
  static ({String id, int slot, bool done, DateTime day})? toggleOf(Uri? uri) {
    if (uri == null || uri.scheme != scheme || uri.host != toggleRoutine) {
      return null;
    }
    final q = uri.queryParameters;
    final id = q['id'];
    final slot = int.tryParse(q['slot'] ?? '');
    final parts = (q['day'] ?? '').split('-').map(int.tryParse).toList();
    if (id == null || id.isEmpty || slot == null || parts.length != 3) {
      return null;
    }
    final [y, m, d] = parts;
    if (y == null || m == null || d == null) return null;
    return (
      id: id,
      slot: slot,
      done: q['done'] == '1',
      day: DateTime.utc(y, m, d),
    );
  }
}
