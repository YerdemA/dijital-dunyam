import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/notifications/reminder_occurrence.dart';
import 'package:dijital_dunyam/core/reminders/data/source_reminders.dart';
import 'package:dijital_dunyam/core/utils/time_zones.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person.dart';
import 'package:dijital_dunyam/features/birthdays/domain/person_repository.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:timezone/timezone.dart' as tz;

/// Notifications for birthdays: [EventTimes.allDayReminderHour] local time
/// on the day, minus each `minutesBefore` (on the wall clock). 29 February
/// birthdays are celebrated on 28 February in common years.
class BirthdayReminderSource implements ReminderSource {
  new(this._people, this._l10n, {this._viewer});

  final PersonRepository _people;
  final AppLocalizations _l10n;

  /// Zone that places all-day dates on the time line; the device zone by
  /// default.
  final tz.Location Function()? _viewer;

  @override
  Future<List<ReminderOccurrence>> occurrencesBetween(
    DateTime fromUtc,
    DateTime toUtc,
  ) async {
    final viewer = _viewer?.call() ?? await TimeZones.device();
    final from = fromUtc.toUtc();
    final to = toUtc.toUtc();
    DateTime localDate(DateTime utc) {
      final t = tz.TZDateTime.from(utc, viewer);
      return DateTime.utc(t.year, t.month, t.day);
    }

    final firstDay = localDate(from);
    final lastDay = localDate(
      to,
    ).add(const Duration(minutes: SourceReminders.maxMinutesBefore));

    final result = <ReminderOccurrence>[];
    for (final person in await _people.getPeople()) {
      if (person.reminderMinutes.isEmpty) continue;
      for (final day in Birthdays.between(person, firstDay, lastDay)) {
        for (final minutes in person.reminderMinutes) {
          final wall = day
              .add(const Duration(hours: EventTimes.allDayReminderHour))
              .subtract(Duration(minutes: minutes));
          final fireAt = tz.TZDateTime(
            viewer,
            wall.year,
            wall.month,
            wall.day,
            wall.hour,
            wall.minute,
          ).toUtc();
          if (fireAt.isBefore(from) || fireAt.isAfter(to)) continue;
          result.add(
            ReminderOccurrence(
              sourceKey: 'birthday:${person.id}:$minutes',
              fireAtUtc: fireAt,
              title: _l10n.birthdayReminderTitle(person.name),
              body: _body(
                person,
                day,
                sameDay:
                    wall.year == day.year &&
                    wall.month == day.month &&
                    wall.day == day.day,
              ),
            ),
          );
        }
      }
    }
    return result;
  }

  String _body(Person person, DateTime day, {required bool sameDay}) {
    final age = Birthdays.ageOn(person, day);
    final date = DateTime(day.year, day.month, day.day);
    if (sameDay) {
      return age == null
          ? _l10n.birthdayReminderToday
          : _l10n.birthdayReminderTodayAge(age);
    }
    return age == null
        ? _l10n.birthdayReminderOn(date)
        : _l10n.birthdayReminderOnAge(date, age);
  }
}
