import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final t0 = DateTime.utc(2026, 11);
  DateTime d(int month, int day) => DateTime.utc(2026, month, day);

  Routine routine({
    RoutineFrequency frequency = RoutineFrequency.daily,
    List<int> weekdays = const [],
    int intervalDays = 1,
    List<int> times = const [],
    DateTime? start,
  }) => Routine(
    id: 'r',
    name: 'Su iç',
    frequency: frequency,
    weekdays: weekdays,
    intervalDays: intervalDays,
    times: times,
    startDate: start ?? d(11, 23),
    createdAt: t0,
    updatedAt: t0,
  );

  RoutineCheck done(DateTime day, [int slot = RoutineSchedule.untimed]) =>
      RoutineCheck(routineId: 'r', day: day, slot: slot, completedAt: t0);

  group('isDue', () {
    test('never before the start day', () {
      final r = routine();
      expect(RoutineSchedule.isDue(r, d(11, 22)), isFalse);
      expect(RoutineSchedule.isDue(r, d(11, 23)), isTrue);
      expect(RoutineSchedule.isDue(r, d(12, 31)), isTrue);
    });

    test('weekdays', () {
      // 23 Nov 2026 is a Monday.
      final r = routine(
        frequency: RoutineFrequency.weekdays,
        weekdays: [DateTime.monday, DateTime.thursday],
      );
      final due = [
        for (var i = 0; i < 14; i++)
          if (RoutineSchedule.isDue(r, RoutineSchedule.addDays(d(11, 23), i)))
            i,
      ];
      expect(due, [0, 3, 7, 10]);
    });

    test('every N days from the start, across a month end', () {
      final r = routine(
        frequency: RoutineFrequency.interval,
        intervalDays: 3,
        start: d(11, 28),
      );
      expect(RoutineSchedule.isDue(r, d(11, 28)), isTrue);
      expect(RoutineSchedule.isDue(r, d(11, 29)), isFalse);
      expect(RoutineSchedule.isDue(r, d(12, 1)), isTrue);
      expect(RoutineSchedule.isDue(r, d(12, 4)), isTrue);
      expect(RoutineSchedule.isDue(r, d(12, 5)), isFalse);
    });

    test('interval across the DST change stays on whole days', () {
      final r = routine(
        frequency: RoutineFrequency.interval,
        intervalDays: 7,
        start: DateTime.utc(2026, 3, 23),
      );
      expect(RoutineSchedule.isDue(r, DateTime.utc(2026, 3, 30)), isTrue);
      expect(RoutineSchedule.isDue(r, DateTime.utc(2026, 4, 6)), isTrue);
    });
  });

  group('completion', () {
    test('every time slot must be done', () {
      final r = routine(times: [480, 1200]);
      expect(RoutineSchedule.slots(r), [480, 1200]);
      expect(RoutineSchedule.isComplete(r, {480}), isFalse);
      expect(RoutineSchedule.isComplete(r, {480, 1200}), isTrue);
    });

    test('an untimed routine has one slot', () {
      final r = routine();
      expect(RoutineSchedule.slots(r), [RoutineSchedule.untimed]);
      expect(RoutineSchedule.isComplete(r, {}), isFalse);
      expect(RoutineSchedule.isComplete(r, {RoutineSchedule.untimed}), isTrue);
    });

    test('past days survive a change of times', () {
      final r = routine(times: [540]);
      expect(RoutineSchedule.isComplete(r, {480}), isTrue);
    });
  });

  group('streak', () {
    final today = d(12, 2);

    test('counts finished days; an unfinished today does not break it', () {
      final r = routine();
      final by = RoutineSchedule.doneByDay('r', [
        done(d(11, 29)),
        done(d(11, 30)),
        done(d(12, 1)),
      ]);
      expect(RoutineSchedule.streak(r, by, today: today), 3);

      final withToday = RoutineSchedule.doneByDay('r', [
        done(d(11, 30)),
        done(d(12, 1)),
        done(today),
      ]);
      expect(RoutineSchedule.streak(r, withToday, today: today), 3);
    });

    test('a missed or partial day ends it', () {
      final r = routine(times: [480, 1200]);
      final by = RoutineSchedule.doneByDay('r', [
        done(d(11, 29), 480),
        done(d(11, 29), 1200),
        done(d(11, 30), 480), // partial
        done(d(12, 1), 480),
        done(d(12, 1), 1200),
      ]);
      expect(RoutineSchedule.streak(r, by, today: today), 1);
    });

    test('days it is not due are skipped', () {
      // Mondays and Thursdays; today Wed 2 Dec.
      final r = routine(
        frequency: RoutineFrequency.weekdays,
        weekdays: [DateTime.monday, DateTime.thursday],
      );
      final by = RoutineSchedule.doneByDay('r', [
        done(d(11, 23)),
        done(d(11, 26)),
        done(d(11, 30)),
      ]);
      expect(RoutineSchedule.streak(r, by, today: today), 3);
    });

    test('un-checked and other routines do not count', () {
      final r = routine();
      final by = RoutineSchedule.doneByDay('r', [
        RoutineCheck(routineId: 'r', day: d(12, 1), slot: -1),
        RoutineCheck(routineId: 'x', day: d(12, 1), slot: -1, completedAt: t0),
      ]);
      expect(RoutineSchedule.streak(r, by, today: today), 0);
    });

    test('stops at the start day', () {
      final r = routine(start: d(12, 1));
      final by = RoutineSchedule.doneByDay('r', [done(d(12, 1)), done(today)]);
      expect(RoutineSchedule.streak(r, by, today: today), 2);
    });
  });

  test('week: the 7 days ending today, oldest first', () {
    final r = routine(
      frequency: RoutineFrequency.weekdays,
      weekdays: [
        DateTime.monday,
        DateTime.tuesday,
        DateTime.wednesday,
        DateTime.friday,
      ],
      times: [480, 1200],
    );
    final by = RoutineSchedule.doneByDay('r', [
      done(d(11, 27), 480),
      done(d(11, 27), 1200),
      done(d(12, 1), 480),
    ]);
    final week = RoutineSchedule.week(r, by, today: d(12, 2));
    expect(week.first.day, d(11, 26));
    expect(week.last.day, d(12, 2));
    expect(week.map((w) => w.status), [
      RoutineDayStatus.notDue, // Thu
      RoutineDayStatus.done, // Fri
      RoutineDayStatus.notDue, // Sat
      RoutineDayStatus.notDue, // Sun
      RoutineDayStatus.missed, // Mon
      RoutineDayStatus.partial, // Tue
      RoutineDayStatus.pending, // Wed (today)
    ]);
  });
}
