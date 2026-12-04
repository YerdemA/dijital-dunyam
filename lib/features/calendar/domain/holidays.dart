import 'dart:convert';

import 'package:flutter/foundation.dart';

/// Turkey's public holidays and religious days. Not stored or synced:
/// public holidays are computed, religious days come from Diyanet's list
/// (`assets/holidays/tr_religious.json`, newer copies from GitHub).
///
/// Dates are floating days (UTC midnight), like the calendar grid's.
enum HolidayKind {
  // Public holidays (fixed dates).
  newYear,
  sovereignty,
  labour,
  youth,
  democracy,
  victory,
  republicEve,
  republic,

  // Religious days (Diyanet).
  ramadanFeastEve,
  ramadanFeast,
  sacrificeFeastEve,
  sacrificeFeast,
  threeMonths,
  regaip,
  mirac,
  berat,
  ramadanStart,
  kadir,
  hijriNewYear,
  ashura,
  mevlid;

  bool get isReligious => index >= ramadanFeastEve.index;

  /// Kandils and Kadir Gecesi: the night begins on the evening of the date.
  bool get isNight =>
      this == regaip ||
      this == mirac ||
      this == berat ||
      this == kadir ||
      this == mevlid;
}

/// How much of the day is off work by law.
enum DayOff {
  none,

  /// From 13:00 (eves).
  half,
  full,
}

@immutable
class Holiday {
  const new(this.date, this.kind, {this.day = 1, this.length = 1});

  final DateTime date;
  final HolidayKind kind;

  /// Day of a feast (1-based) and its length; 1/1 for single days.
  final int day;
  final int length;

  DayOff get dayOff => switch (kind) {
    HolidayKind.republicEve ||
    HolidayKind.ramadanFeastEve ||
    HolidayKind.sacrificeFeastEve => DayOff.half,
    HolidayKind.ramadanFeast || HolidayKind.sacrificeFeast => DayOff.full,
    _ when !kind.isReligious => DayOff.full,
    _ => DayOff.none,
  };

  @override
  bool operator ==(Object other) =>
      other is Holiday &&
      other.date == date &&
      other.kind == kind &&
      other.day == day &&
      other.length == length;

  @override
  int get hashCode => Object.hash(date, kind, day, length);

  @override
  String toString() =>
      'Holiday(${date.toIso8601String().substring(0, 10)}, ${kind.name}'
      '${length > 1 ? ' $day/$length' : ''})';
}

/// Diyanet's religious days for some years.
@immutable
class ReligiousDays {
  const new({
    required this.version,
    required this.firstYear,
    required this.lastYear,
    required this.days,
  });

  /// Reads the JSON list. Throws [FormatException] when it is not one.
  factory parse(String source) {
    final json = jsonDecode(source);
    if (json is! Map<String, Object?>) {
      throw const FormatException('not an object');
    }
    final version = json['version'];
    final first = json['firstYear'];
    final last = json['lastYear'];
    final list = json['days'];
    if (version is! int || first is! int || last is! int || list is! List) {
      throw const FormatException('missing fields');
    }
    final kinds = {
      for (final k in HolidayKind.values)
        if (k.isReligious) k.name: k,
    };
    final days = <Holiday>[];
    for (final entry in list) {
      if (entry is! Map<String, Object?>) {
        throw const FormatException('bad day');
      }
      final kind = kinds[entry['kind']];
      final date = DateTime.tryParse('${entry['date']}');
      final length = entry['length'] ?? 1;
      // Unknown kinds come from a newer app: skipped, not an error.
      if (kind == null) continue;
      if (date == null || length is! int || length < 1 || length > 9) {
        throw const FormatException('bad day');
      }
      final start = DateTime.utc(date.year, date.month, date.day);
      for (var i = 0; i < length; i++) {
        days.add(
          Holiday(
            DateTime.utc(start.year, start.month, start.day + i),
            kind,
            day: i + 1,
            length: length,
          ),
        );
      }
    }
    return ReligiousDays(
      version: version,
      firstYear: first,
      lastYear: last,
      days: days,
    );
  }

  static const ReligiousDays empty = ReligiousDays(
    version: 0,
    firstYear: 0,
    lastYear: 0,
    days: [],
  );

  /// Bigger = newer list (a remote copy replaces the bundled one only when
  /// newer).
  final int version;
  final int firstYear;
  final int lastYear;

  /// Feasts expanded to one entry per day.
  final List<Holiday> days;
}

/// Which days to show.
@immutable
class HolidayFilter {
  const new({this.official = true, this.religious = true});

  final bool official;
  final bool religious;

  bool get any => official || religious;

  /// Ramazan and Kurban Bayramı (and their eves) are public holidays as
  /// well as religious days: either switch shows them.
  bool allows(HolidayKind kind) => switch (kind) {
    HolidayKind.ramadanFeastEve ||
    HolidayKind.ramadanFeast ||
    HolidayKind.sacrificeFeastEve ||
    HolidayKind.sacrificeFeast => official || religious,
    _ when kind.isReligious => religious,
    _ => official,
  };
}

abstract final class Holidays {
  /// Fixed-date public holidays of [year] (law 2429).
  static List<Holiday> official(int year) => [
    Holiday(DateTime.utc(year), HolidayKind.newYear),
    Holiday(DateTime.utc(year, 4, 23), HolidayKind.sovereignty),
    Holiday(DateTime.utc(year, 5), HolidayKind.labour),
    Holiday(DateTime.utc(year, 5, 19), HolidayKind.youth),
    Holiday(DateTime.utc(year, 7, 15), HolidayKind.democracy),
    Holiday(DateTime.utc(year, 8, 30), HolidayKind.victory),
    Holiday(DateTime.utc(year, 10, 28), HolidayKind.republicEve),
    Holiday(DateTime.utc(year, 10, 29), HolidayKind.republic),
  ];

  /// Holidays on days from [from] to [to] (inclusive), by date then
  /// public holidays first.
  static List<Holiday> between(
    DateTime from,
    DateTime to,
    ReligiousDays religious,
    HolidayFilter filter,
  ) {
    if (!filter.any) return const [];
    final start = _day(from);
    final end = _day(to);
    bool inRange(Holiday h) => !h.date.isBefore(start) && !h.date.isAfter(end);
    final result =
        [
          if (filter.official)
            for (var y = start.year; y <= end.year; y++)
              ...official(y).where(inRange),
          ...religious.days.where((h) => filter.allows(h.kind) && inRange(h)),
        ]..sort((a, b) {
          final byDate = a.date.compareTo(b.date);
          return byDate != 0 ? byDate : a.kind.index.compareTo(b.kind.index);
        });
    return result;
  }

  static Map<DateTime, List<Holiday>> byDay(List<Holiday> holidays) {
    final result = <DateTime, List<Holiday>>{};
    for (final h in holidays) {
      result.putIfAbsent(h.date, () => []).add(h);
    }
    return result;
  }

  /// Whether [day] is off work: a weekend or a full-day holiday.
  static bool isDayOff(DateTime day, Map<DateTime, List<Holiday>> byDay) =>
      day.weekday >= DateTime.saturday ||
      (byDay[day] ?? const []).any((h) => h.dayOff == DayOff.full);

  /// Breaks of three days or more made of weekends and public holidays in
  /// [holidays], each with the workdays that would join it to a
  /// neighbouring break (one or two "bridge" days).
  static List<LongBreak> longBreaks(List<Holiday> holidays) {
    final map = byDay(holidays);
    final offDays = {
      for (final h in holidays)
        if (h.dayOff == DayOff.full) h.date,
    };
    final seen = <DateTime>{};
    final result = <LongBreak>[];
    for (final day in offDays.toList()..sort()) {
      if (seen.contains(day)) continue;
      var start = day;
      var end = day;
      while (isDayOff(_add(start, -1), map)) {
        start = _add(start, -1);
      }
      while (isDayOff(_add(end, 1), map)) {
        end = _add(end, 1);
      }
      for (var d = start; !d.isAfter(end); d = _add(d, 1)) {
        seen.add(d);
      }

      // Up to two workdays between this break and the next/previous days
      // off: taking them off makes one longer break.
      List<DateTime> bridge(int step) {
        final days = <DateTime>[];
        var d = _add(step > 0 ? end : start, step);
        while (days.length < 2 && !isDayOff(d, map)) {
          days.add(d);
          d = _add(d, step);
        }
        return days.length == 1 || (days.length == 2 && isDayOff(d, map))
            ? days
            : const [];
      }

      final length = end.difference(start).inDays + 1;
      final before = bridge(-1);
      final after = bridge(1);
      // The shorter bridge that joins this break with the next days off.
      final join = switch ((before.length, after.length)) {
        (0, 0) => const <DateTime>[],
        (0, _) => after,
        (_, 0) => before,
        _ => before.length <= after.length ? before : after,
      };
      if (length < 3 && join.isEmpty) continue;
      var joinedStart = start;
      var joinedEnd = end;
      if (join.isNotEmpty) {
        if (join.first.isAfter(end)) {
          joinedEnd = _add(join.last, 1);
          while (isDayOff(_add(joinedEnd, 1), map)) {
            joinedEnd = _add(joinedEnd, 1);
          }
        } else {
          joinedStart = _add(join.last, -1);
          while (isDayOff(_add(joinedStart, -1), map)) {
            joinedStart = _add(joinedStart, -1);
          }
        }
      }
      result.add(
        LongBreak(
          start: start,
          end: end,
          bridgeDays: (join.toList()..sort()),
          joinedLength: join.isEmpty
              ? length
              : joinedEnd.difference(joinedStart).inDays + 1,
        ),
      );
    }
    return result;
  }

  static DateTime _day(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  static DateTime _add(DateTime d, int days) =>
      DateTime.utc(d.year, d.month, d.day + days);
}

/// Days off in a row around public holidays.
@immutable
class LongBreak {
  const new({
    required this.start,
    required this.end,
    required this.bridgeDays,
    required this.joinedLength,
  });

  final DateTime start;
  final DateTime end;

  /// Workdays to take off to make [joinedLength] days; empty when none
  /// helps.
  final List<DateTime> bridgeDays;
  final int joinedLength;

  int get length => end.difference(start).inDays + 1;

  @override
  String toString() =>
      'LongBreak($start–$end, $length days, +${bridgeDays.length} → '
      '$joinedLength)';
}
