import 'package:flutter/foundation.dart';

enum RecurrenceFrequency { daily, weekly, monthly, yearly }

enum RecurrenceEnd { never, until, count }

/// The recurrence choices the event form offers, convertible to and from an
/// RRULE string. Rules outside this subset (BYMONTHDAY, BYSETPOS, ordinal
/// BYDAY...) parse to `null` and are kept as they are.
@immutable
class RecurrenceSpec {
  const new({
    required this.frequency,
    this.interval = 1,
    this.weekdays = const {},
    this.end = RecurrenceEnd.never,
    this.until,
    this.count,
  });

  final RecurrenceFrequency frequency;

  /// Every [interval] days / weeks / months / years (≥ 1).
  final int interval;

  /// Weekly only: `DateTime.monday`..`DateTime.sunday`. Empty = the weekday
  /// of the series start.
  final Set<int> weekdays;

  final RecurrenceEnd end;

  /// Last date (inclusive, floating date) when [end] is
  /// [RecurrenceEnd.until].
  final DateTime? until;

  /// Total occurrences, counted from the series start, when [end] is
  /// [RecurrenceEnd.count].
  final int? count;

  static const int maxInterval = 99;
  static const int maxCount = 999;

  static const Map<RecurrenceFrequency, String> _freqNames = {
    RecurrenceFrequency.daily: 'DAILY',
    RecurrenceFrequency.weekly: 'WEEKLY',
    RecurrenceFrequency.monthly: 'MONTHLY',
    RecurrenceFrequency.yearly: 'YEARLY',
  };

  static const _dayNames = ['MO', 'TU', 'WE', 'TH', 'FR', 'SA', 'SU'];

  RecurrenceSpec copyWith({
    RecurrenceFrequency? frequency,
    int? interval,
    Set<int>? weekdays,
    RecurrenceEnd? end,
    DateTime? until,
    int? count,
  }) => RecurrenceSpec(
    frequency: frequency ?? this.frequency,
    interval: interval ?? this.interval,
    weekdays: weekdays ?? this.weekdays,
    end: end ?? this.end,
    until: until ?? this.until,
    count: count ?? this.count,
  );

  /// `RRULE:...`. UNTIL is the end of the [until] day in wall time (the
  /// recurrence engine works on wall-clock times).
  String toRrule() {
    final parts = ['FREQ=${_freqNames[frequency]}'];
    if (interval > 1) parts.add('INTERVAL=$interval');
    if (frequency == RecurrenceFrequency.weekly && weekdays.isNotEmpty) {
      final days = weekdays.toList()..sort();
      parts.add('BYDAY=${days.map((d) => _dayNames[d - 1]).join(',')}');
    }
    switch (end) {
      case RecurrenceEnd.never:
        break;
      case RecurrenceEnd.until:
        final u = until!;
        parts.add(
          'UNTIL=${u.year.toString().padLeft(4, '0')}${_two(u.month)}'
          '${_two(u.day)}T235959Z',
        );
      case RecurrenceEnd.count:
        parts.add('COUNT=$count');
    }
    return 'RRULE:${parts.join(';')}';
  }

  /// Parses rules this form can show; `null` for anything else.
  static RecurrenceSpec? tryParse(String rrule) {
    final body = rrule.startsWith('RRULE:') ? rrule.substring(6) : rrule;
    final fields = <String, String>{};
    for (final part in body.split(';')) {
      final i = part.indexOf('=');
      if (i <= 0) return null;
      fields[part.substring(0, i).toUpperCase()] = part.substring(i + 1);
    }
    const known = {'FREQ', 'INTERVAL', 'BYDAY', 'UNTIL', 'COUNT', 'WKST'};
    if (!fields.keys.every(known.contains)) return null;

    final frequency = _freqNames.entries
        .where((e) => e.value == fields['FREQ'])
        .map((e) => e.key)
        .firstOrNull;
    if (frequency == null) return null;

    final interval = int.tryParse(fields['INTERVAL'] ?? '1');
    if (interval == null || interval < 1) return null;

    var weekdays = <int>{};
    final byDay = fields['BYDAY'];
    if (byDay != null) {
      if (frequency != RecurrenceFrequency.weekly) return null;
      for (final name in byDay.split(',')) {
        final i = _dayNames.indexOf(name);
        if (i < 0) return null; // ordinals such as 1MO
        weekdays = {...weekdays, i + 1};
      }
    }

    final untilText = fields['UNTIL'];
    final countText = fields['COUNT'];
    if (untilText != null && countText != null) return null;
    if (untilText != null) {
      final m = RegExp(r'^(\d{4})(\d{2})(\d{2})').firstMatch(untilText);
      if (m == null) return null;
      return RecurrenceSpec(
        frequency: frequency,
        interval: interval,
        weekdays: weekdays,
        end: RecurrenceEnd.until,
        until: DateTime.utc(
          int.parse(m[1]!),
          int.parse(m[2]!),
          int.parse(m[3]!),
        ),
      );
    }
    if (countText != null) {
      final count = int.tryParse(countText);
      if (count == null || count < 1) return null;
      return RecurrenceSpec(
        frequency: frequency,
        interval: interval,
        weekdays: weekdays,
        end: RecurrenceEnd.count,
        count: count,
      );
    }
    return RecurrenceSpec(
      frequency: frequency,
      interval: interval,
      weekdays: weekdays,
    );
  }

  static String _two(int v) => v.toString().padLeft(2, '0');

  @override
  bool operator ==(Object other) =>
      other is RecurrenceSpec &&
      other.frequency == frequency &&
      other.interval == interval &&
      setEquals(other.weekdays, weekdays) &&
      other.end == end &&
      other.until == until &&
      other.count == count;

  @override
  int get hashCode => Object.hash(
    frequency,
    interval,
    Object.hashAllUnordered(weekdays),
    end,
    until,
    count,
  );
}
