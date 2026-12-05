import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/notifications/reminder_occurrence.dart';
import 'package:dijital_dunyam/core/utils/time_zones.dart';
import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:dijital_dunyam/features/routines/domain/routine_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:timezone/timezone.dart' as tz;

/// One time slot of a routine on one day.
@immutable
class RoutineSlotRef {
  const new({required this.routineId, required this.day, required this.slot});

  final String routineId;

  /// Floating date.
  final DateTime day;
  final int slot;

  /// `routine:<id>:<yyyy-mm-dd>:<slot>`; the reminder's source key.
  String get key => 'routine:$routineId:${_date(day)}:$slot';

  static RoutineSlotRef? tryParse(String key) {
    final parts = key.split(':');
    if (parts.length != 4 || parts[0] != 'routine') return null;
    final day = DateTime.tryParse('${parts[2]}T00:00:00Z');
    final slot = int.tryParse(parts[3]);
    if (parts[1].isEmpty || day == null || slot == null) return null;
    if (_date(day) != parts[2]) return null;
    return RoutineSlotRef(routineId: parts[1], day: day, slot: slot);
  }

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}-'
      '${d.month.toString().padLeft(2, '0')}-'
      '${d.day.toString().padLeft(2, '0')}';

  @override
  bool operator ==(Object other) =>
      other is RoutineSlotRef &&
      other.routineId == routineId &&
      other.day == day &&
      other.slot == slot;

  @override
  int get hashCode => Object.hash(routineId, day, slot);
}

/// Buttons of routine notifications: "Tamamlandı" and "10 dk ertele".
abstract final class RoutineNotificationActions {
  static const String done = 'done';
  static const String snooze = 'snooze';
  static const Duration snoozeFor = Duration(minutes: 10);

  /// `<action>|<slot key>`.
  static String encode(String action, RoutineSlotRef ref) =>
      '$action|${ref.key}';

  static ({String action, RoutineSlotRef ref})? decode(String id) {
    final bar = id.indexOf('|');
    if (bar < 0) return null;
    final action = id.substring(0, bar);
    if (action != done && action != snooze) return null;
    final ref = RoutineSlotRef.tryParse(id.substring(bar + 1));
    return ref == null ? null : (action: action, ref: ref);
  }

  static List<ReminderAction> forSlot(
    AppLocalizations l10n,
    RoutineSlotRef ref,
  ) => [
    ReminderAction(encode(done, ref), l10n.routineActionDone),
    ReminderAction(encode(snooze, ref), l10n.routineActionSnooze),
  ];

  /// Applies a routine action id; returns `false` for anything else (e.g.
  /// the payload of a tapped notification) or a routine that is gone.
  static Future<bool> apply(RoutineRepository routines, String id) async {
    final decoded = decode(id);
    if (decoded == null) return false;
    final ref = decoded.ref;
    if (await routines.getRoutine(ref.routineId) == null) return false;
    if (decoded.action == done) {
      await routines.setDone(ref.routineId, ref.day, ref.slot, done: true);
    } else {
      await routines.snooze(
        ref.routineId,
        ref.day,
        ref.slot,
        clock.now().toUtc().add(snoozeFor),
      );
    }
    return true;
  }
}

/// Notifications at each time of routines with [Routine.remind], on the days
/// they are due (wall clock of the device zone). Done slots (or finished
/// days) are skipped; a snoozed slot fires again at its snooze time.
class RoutineReminderSource implements ReminderSource {
  new(this._routines, this._l10n, {this._viewer});

  final RoutineRepository _routines;
  final AppLocalizations _l10n;

  /// Zone of the wall-clock times; the device zone by default.
  final tz.Location Function()? _viewer;

  @override
  Future<List<ReminderOccurrence>> occurrencesBetween(
    DateTime fromUtc,
    DateTime toUtc,
  ) async {
    final zone = _viewer?.call() ?? await TimeZones.device();
    final from = fromUtc.toUtc();
    final to = toUtc.toUtc();
    DateTime localDate(DateTime utc) {
      final t = tz.TZDateTime.from(utc, zone);
      return DateTime.utc(t.year, t.month, t.day);
    }

    final routines = [
      for (final r in await _routines.getRoutines())
        if (r.remind && r.times.isNotEmpty) r,
    ];
    if (routines.isEmpty) return const [];

    // A snooze may move a slot of the previous day into the range.
    final firstDay = RoutineSchedule.addDays(localDate(from), -1);
    final lastDay = localDate(to);
    // Flexible routines count their week or month so far.
    final monthStart = DateTime.utc(firstDay.year, firstDay.month);
    final weekBefore = RoutineSchedule.addDays(firstDay, -DateTime.daysPerWeek);
    final checkList = await _routines.getChecks(
      from: monthStart.isBefore(weekBefore) ? monthStart : weekBefore,
      to: lastDay,
    );
    final checks = {
      for (final c in checkList)
        RoutineSlotRef(routineId: c.routineId, day: c.day, slot: c.slot): c,
    };
    // Done slots per routine and day, including times the routine no longer
    // has (see RoutineSchedule.isComplete).
    final done = <(String, DateTime), Set<int>>{};
    for (final c in checkList) {
      if (c.completedAt != null) {
        done.putIfAbsent((c.routineId, c.day), () => {}).add(c.slot);
      }
    }
    bool inRange(DateTime t) => !t.isBefore(from) && !t.isAfter(to);

    final result = <ReminderOccurrence>[];
    for (final routine in routines) {
      for (
        var day = firstDay;
        !day.isAfter(lastDay);
        day = RoutineSchedule.addDays(day, 1)
      ) {
        if (!RoutineSchedule.isDue(routine, day)) continue;
        final doneSlots = done[(routine.id, day)] ?? const <int>{};
        if (RoutineSchedule.isComplete(routine, doneSlots)) continue;
        String? goalBody;
        if (routine.frequency.isFlexible) {
          final byDay = {
            for (final MapEntry(key: (id, d), :value) in done.entries)
              if (id == routine.id) d: value,
          };
          if (!RoutineSchedule.needsReminder(routine, byDay, day)) continue;
          final p = RoutineSchedule.progress(routine, byDay, day);
          goalBody = routine.frequency == RoutineFrequency.timesPerMonth
              ? _l10n.routineReminderMonthLeft(p.target - p.done)
              : _l10n.routineReminderWeekLeft(p.target - p.done);
        }
        for (final slot in routine.times) {
          if (doneSlots.contains(slot)) continue;
          final ref = RoutineSlotRef(
            routineId: routine.id,
            day: day,
            slot: slot,
          );
          final at = tz.TZDateTime(
            zone,
            day.year,
            day.month,
            day.day,
            slot ~/ 60,
            slot % 60,
          );
          final time = DateTime(2000, 1, 1, at.hour, at.minute);
          final actions = RoutineNotificationActions.forSlot(_l10n, ref);
          if (inRange(at.toUtc())) {
            result.add(
              ReminderOccurrence(
                sourceKey: ref.key,
                fireAtUtc: at.toUtc(),
                title: routine.name,
                body: goalBody ?? _l10n.routineReminderBody(time),
                actions: actions,
              ),
            );
          }
          final snoozed = checks[ref]?.snoozedUntil;
          if (snoozed != null && inRange(snoozed)) {
            result.add(
              ReminderOccurrence(
                sourceKey: ref.key,
                fireAtUtc: snoozed,
                title: routine.name,
                body: _l10n.routineReminderSnoozedBody(time),
                actions: actions,
              ),
            );
          }
        }
      }
    }
    return result;
  }
}
