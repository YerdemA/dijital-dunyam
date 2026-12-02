import 'package:freezed_annotation/freezed_annotation.dart';

part 'person.freezed.dart';

/// Someone whose birthday is tracked.
@freezed
abstract class Person with _$Person {
  const factory({
    required String id,
    required String name,

    /// Birthday month (1–12) and day (1–31, valid for the month; 29 Feb
    /// allowed).
    required int month,
    required int day,
    required DateTime createdAt,
    required DateTime updatedAt,

    /// Birth year, if known (shows the age).
    int? year,
    String? note,

    /// Minutes before the birthday's reminder hour
    /// (`EventTimes.allDayReminderHour`); sorted, distinct. 0 = on the day,
    /// 1440 = a day before, 10080 = a week before.
    @Default(<int>[]) List<int> reminderMinutes,
  }) = _Person;
}

/// Birthday arithmetic on floating dates (UTC midnight of a calendar date).
abstract final class Birthdays {
  static const int minYear = 1900;

  /// Reminder presets of the person form.
  static const int onTheDay = 0;
  static const int dayBefore = 24 * 60;
  static const int weekBefore = 7 * 24 * 60;

  static bool isLeapYear(int year) =>
      (year % 4 == 0 && year % 100 != 0) || year % 400 == 0;

  /// Days in [month] of a leap year (so 29 Feb is a valid birthday).
  static int maxDay(int month) => DateTime.utc(2024, month + 1, 0).day;

  /// Whether the fields form a valid birthday; [currentYear] bounds [year].
  static bool isValid({
    required int month,
    required int day,
    required int currentYear,
    int? year,
  }) {
    if (month < 1 || month > 12) return false;
    if (day < 1 || day > maxDay(month)) return false;
    if (year == null) return true;
    if (year < minYear || year > currentYear) return false;
    return !(month == 2 && day == 29 && !isLeapYear(year));
  }

  /// The birthday in [year]; 29 Feb falls on 28 Feb in common years.
  static DateTime inYear(Person person, int year) {
    final day = person.month == 2 && person.day == 29 && !isLeapYear(year)
        ? 28
        : person.day;
    return DateTime.utc(year, person.month, day);
  }

  /// Next birthday on or after [today] (a floating date).
  static DateTime next(Person person, DateTime today) {
    final thisYear = inYear(person, today.year);
    return thisYear.isBefore(today) ? inYear(person, today.year + 1) : thisYear;
  }

  /// Whole days from [today] to [date] (both floating dates).
  static int daysBetween(DateTime today, DateTime date) =>
      date.difference(today).inDays;

  /// Age reached on the birthday [date]; `null` without a birth year.
  static int? ageOn(Person person, DateTime date) {
    final year = person.year;
    return year == null ? null : date.year - year;
  }

  /// Birthdays of [person] from [from] to [to] (inclusive floating dates),
  /// never before the birth year.
  static List<DateTime> between(Person person, DateTime from, DateTime to) {
    final first = person.year == null || person.year! < from.year
        ? from.year
        : person.year!;
    return [
      for (var y = first; y <= to.year; y++)
        if (inYear(person, y) case final d
            when !d.isBefore(from) && !d.isAfter(to))
          d,
    ];
  }
}
