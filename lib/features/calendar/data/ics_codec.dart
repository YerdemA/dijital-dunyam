import 'dart:convert';

import 'package:dijital_dunyam/core/reminders/data/source_reminders.dart';
import 'package:dijital_dunyam/core/utils/time_zones.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/calendar/domain/event_recurrence.dart';
import 'package:timezone/timezone.dart' as tz;

/// An event read from an iCalendar file, ready for `createEvent` (same time
/// representation as [Event]).
class IcsEvent {
  const new({
    required this.title,
    required this.allDay,
    required this.start,
    required this.end,
    required this.timeZone,
    this.note,
    this.rrule,
    this.exDates = const [],
    this.reminderMinutes = const [],
  });

  final String title;
  final bool allDay;
  final DateTime start;
  final DateTime end;
  final String timeZone;
  final String? note;
  final String? rrule;
  final List<DateTime> exDates;
  final List<int> reminderMinutes;

  @override
  String toString() => 'IcsEvent($title, $start – $end, $rrule)';
}

/// What [IcsCodec.decode] found.
class IcsReadResult {
  const new({required this.events, required this.skipped});

  final List<IcsEvent> events;

  /// Events that could not be used (no start, a changed single occurrence
  /// of a series, cancelled...).
  final int skipped;
}

/// The file is not an iCalendar file.
class IcsFormatException implements Exception {
  const new(this.message);

  final String message;

  @override
  String toString() => 'IcsFormatException: $message';
}

/// RFC 5545 (iCalendar) export and import of calendar events. Pure: needs
/// only the time zone database.
///
/// Export: single timed events are written in UTC; repeating timed events
/// as wall-clock times with their IANA `TZID`, so the series keeps its local
/// hour across DST; all-day events as dates (end exclusive, as the standard
/// says). Reminders become `VALARM`s.
///
/// Import: `TZID`s unknown to the database (e.g. Windows names from
/// Outlook) and floating times are placed in the device zone. Changed
/// single occurrences (`RECURRENCE-ID`) and cancelled events are skipped.
abstract final class IcsCodec {
  static const String _productId = '-//Sebbo//Sebbo Calendar//TR';
  static const int _lineOctets = 75;

  // --------------------------------------------------------------- export

  /// A complete `VCALENDAR` with [events]; [now] stamps `DTSTAMP`.
  static String encode(Iterable<Event> events, {required DateTime now}) {
    final lines = <String>[
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:$_productId',
      'CALSCALE:GREGORIAN',
    ];
    final stamp = _utcStamp(now);
    for (final e in events) {
      lines
        ..add('BEGIN:VEVENT')
        ..add('UID:${e.id}@sebbo')
        ..add('DTSTAMP:$stamp')
        ..add('SUMMARY:${_escape(e.title)}');
      if (e.note case final note? when note.trim().isNotEmpty) {
        lines.add('DESCRIPTION:${_escape(note)}');
      }
      if (e.allDay) {
        lines
          ..add('DTSTART;VALUE=DATE:${_date(e.start)}')
          ..add(
            'DTEND;VALUE=DATE:${_date(e.end.add(const Duration(days: 1)))}',
          );
      } else if (e.rrule == null) {
        lines
          ..add('DTSTART:${_utcStamp(e.start)}')
          ..add('DTEND:${_utcStamp(e.end)}');
      } else {
        final zone = TimeZones.location(e.timeZone);
        lines
          ..add('DTSTART;TZID=${zone.name}:${_wall(e.start, zone)}')
          ..add('DTEND;TZID=${zone.name}:${_wall(e.end, zone)}');
      }
      if (e.rrule case final rrule?) {
        lines.add(rrule.startsWith('RRULE:') ? rrule : 'RRULE:$rrule');
        for (final x in e.exDates) {
          if (e.allDay) {
            lines.add('EXDATE;VALUE=DATE:${_date(x)}');
          } else {
            final zone = TimeZones.location(e.timeZone);
            lines.add('EXDATE;TZID=${zone.name}:${_wall(x, zone)}');
          }
        }
      }
      for (final minutes in e.reminderMinutes) {
        lines
          ..add('BEGIN:VALARM')
          ..add('ACTION:DISPLAY')
          ..add('DESCRIPTION:${_escape(e.title)}')
          ..add('TRIGGER:${_duration(_triggerMinutes(e, minutes))}')
          ..add('END:VALARM');
      }
      lines.add('END:VEVENT');
    }
    lines.add('END:VCALENDAR');
    return '${lines.map(_fold).join('\r\n')}\r\n';
  }

  /// Alarm offset from the start: all-day reminders fire at the reminder
  /// hour of the day ([EventTimes.allDayReminderHour]).
  static int _triggerMinutes(Event e, int minutesBefore) => e.allDay
      ? EventTimes.allDayReminderHour * 60 - minutesBefore
      : -minutesBefore;

  static String _two(int n) => n.toString().padLeft(2, '0');

  static String _date(DateTime d) =>
      '${d.year.toString().padLeft(4, '0')}${_two(d.month)}${_two(d.day)}';

  static String _time(DateTime d) =>
      '${_two(d.hour)}${_two(d.minute)}${_two(d.second)}';

  static String _utcStamp(DateTime d) {
    final u = d.toUtc();
    return '${_date(u)}T${_time(u)}Z';
  }

  static String _wall(DateTime instant, tz.Location zone) {
    final t = tz.TZDateTime.from(instant, zone);
    return '${_date(t)}T${_time(t)}';
  }

  /// `-PT10M`, `PT9H`, `-P1D`, `-P1W`... for a signed number of minutes.
  static String _duration(int minutes) {
    final sign = minutes < 0 ? '-' : '';
    var m = minutes.abs();
    if (m == 0) return 'PT0M';
    if (m % (7 * 24 * 60) == 0) return '${sign}P${m ~/ (7 * 24 * 60)}W';
    final days = m ~/ (24 * 60);
    m %= 24 * 60;
    final hours = m ~/ 60;
    m %= 60;
    final time = [if (hours > 0) '${hours}H', if (m > 0) '${m}M'].join();
    return '${sign}P${days > 0 ? '${days}D' : ''}'
        '${time.isEmpty ? '' : 'T$time'}';
  }

  static String _escape(String text) => text
      .replaceAll(r'\', r'\\')
      .replaceAll(';', r'\;')
      .replaceAll(',', r'\,')
      .replaceAll('\r\n', r'\n')
      .replaceAll('\n', r'\n');

  /// Splits a line into chunks of at most [_lineOctets] UTF-8 bytes
  /// (continuation lines start with a space), never inside a character.
  static String _fold(String line) {
    if (utf8.encode(line).length <= _lineOctets) return line;
    final out = StringBuffer();
    var count = 0;
    var limit = _lineOctets;
    for (final rune in line.runes) {
      final char = String.fromCharCode(rune);
      final size = utf8.encode(char).length;
      if (count + size > limit) {
        out.write('\r\n ');
        count = 0;
        limit = _lineOctets - 1; // the leading space counts
      }
      out.write(char);
      count += size;
    }
    return out.toString();
  }

  // --------------------------------------------------------------- import

  /// Events of an iCalendar file. [viewer] places floating times and
  /// unknown zones (default: the device zone). Throws
  /// [IcsFormatException] when [text] is not a calendar.
  static IcsReadResult decode(String text, {tz.Location? viewer}) {
    final local = viewer ?? tz.local;
    final lines = _unfold(text);
    if (!lines.any((l) => l.name == 'BEGIN' && l.value == 'VCALENDAR')) {
      throw const IcsFormatException('no VCALENDAR');
    }
    final events = <IcsEvent>[];
    var skipped = 0;
    List<_Line>? current;
    List<_Line>? alarm;
    var alarms = <List<_Line>>[];
    var depth = 0; // nested components inside a VEVENT (other than VALARM)

    for (final line in lines) {
      if (current == null) {
        if (line.name == 'BEGIN' && line.value == 'VEVENT') {
          current = [];
          alarms = [];
        }
        continue;
      }
      if (line.name == 'BEGIN') {
        if (line.value == 'VALARM') {
          alarm = [];
        } else {
          depth++;
        }
        continue;
      }
      if (line.name == 'END') {
        if (line.value == 'VALARM' && alarm != null) {
          alarms.add(alarm);
          alarm = null;
        } else if (line.value == 'VEVENT' && depth == 0) {
          final event = _event(current, alarms, local);
          if (event == null) {
            skipped++;
          } else {
            events.add(event);
          }
          current = null;
        } else if (depth > 0) {
          depth--;
        }
        continue;
      }
      if (depth > 0) continue;
      (alarm ?? current).add(line);
    }
    return IcsReadResult(events: events, skipped: skipped);
  }

  static List<_Line> _unfold(String text) {
    final raw = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');
    final joined = <String>[];
    for (final l in raw.split('\n')) {
      if ((l.startsWith(' ') || l.startsWith('\t')) && joined.isNotEmpty) {
        joined.last += l.substring(1);
      } else if (l.isNotEmpty) {
        joined.add(l);
      }
    }
    return [for (final l in joined) ?_Line.parse(l)];
  }

  static IcsEvent? _event(
    List<_Line> props,
    List<List<_Line>> alarms,
    tz.Location local,
  ) {
    _Line? first(String name) {
      for (final p in props) {
        if (p.name == name) return p;
      }
      return null;
    }

    if (first('RECURRENCE-ID') != null) return null;
    if (first('STATUS')?.value.toUpperCase() == 'CANCELLED') return null;
    final startLine = first('DTSTART');
    if (startLine == null) return null;
    final start = _parseTime(startLine, local);
    if (start == null) return null;

    final title = _unescape(first('SUMMARY')?.value ?? '').trim();
    final note = _unescape(first('DESCRIPTION')?.value ?? '').trim();
    final zoneName = start.zone.name;

    DateTime? end;
    if (first('DTEND') case final e?) {
      end = _parseTime(e, local)?.value;
    } else if (first('DURATION') case final d?) {
      final minutes = _parseDuration(d.value);
      if (minutes != null) end = start.value.add(Duration(minutes: minutes));
    }

    final DateTime startValue;
    final DateTime endValue;
    if (start.allDay) {
      startValue = start.value;
      // DTEND is exclusive; Event.end is the last day.
      final exclusive = end == null
          ? startValue.add(const Duration(days: 1))
          : EventTimes.floatingDate(end);
      final last = exclusive.subtract(const Duration(days: 1));
      endValue = last.isBefore(startValue) ? startValue : last;
    } else {
      startValue = start.value;
      endValue = end == null || end.isBefore(startValue) ? startValue : end;
    }

    String? rrule;
    if (first('RRULE') case final r?) {
      final candidate = 'RRULE:${r.value}';
      if (EventRecurrence.isValid(candidate)) rrule = candidate;
    }

    final exDates = <DateTime>[
      if (rrule != null)
        for (final x in props.where((p) => p.name == 'EXDATE'))
          for (final part in x.value.split(','))
            if (_parseTime(x.withValue(part.trim()), local) case final t?)
              if (start.allDay) EventTimes.floatingDate(t.value) else t.value,
    ];

    final reminders = <int>{};
    for (final a in alarms) {
      final trigger = a.where((l) => l.name == 'TRIGGER').firstOrNull;
      if (trigger == null || trigger.params['VALUE'] == 'DATE-TIME') continue;
      if (trigger.params['RELATED'] == 'END') continue;
      final offset = _parseDuration(trigger.value);
      if (offset == null) continue;
      final before = start.allDay
          ? EventTimes.allDayReminderHour * 60 - offset
          : -offset;
      if (before >= 0 && before <= SourceReminders.maxMinutesBefore) {
        reminders.add(before);
      }
    }

    return IcsEvent(
      title: title.isEmpty ? '-' : title,
      allDay: start.allDay,
      start: startValue,
      end: endValue,
      timeZone: start.allDay ? TimeZones.localName : zoneName,
      note: note.isEmpty ? null : note,
      rrule: rrule,
      exDates: exDates..sort(),
      reminderMinutes: reminders.toList()..sort(),
    );
  }

  static final RegExp _dateTime = RegExp(
    r'^(\d{4})(\d{2})(\d{2})(?:T(\d{2})(\d{2})(\d{2})?(Z)?)?$',
  );

  /// A `DTSTART`-like value: a floating date (all-day) or a UTC instant.
  static ({DateTime value, bool allDay, tz.Location zone})? _parseTime(
    _Line line,
    tz.Location local,
  ) {
    final m = _dateTime.firstMatch(line.value.trim());
    if (m == null) return null;
    final y = int.parse(m[1]!);
    final mo = int.parse(m[2]!);
    final d = int.parse(m[3]!);
    if (m[4] == null || line.params['VALUE'] == 'DATE') {
      return (value: DateTime.utc(y, mo, d), allDay: true, zone: local);
    }
    final h = int.parse(m[4]!);
    final mi = int.parse(m[5]!);
    final s = int.parse(m[6] ?? '0');
    if (m[7] != null) {
      return (
        value: DateTime.utc(y, mo, d, h, mi, s),
        allDay: false,
        zone: local,
      );
    }
    final zone = _zone(line.params['TZID'], local);
    return (
      value: tz.TZDateTime(zone, y, mo, d, h, mi, s).toUtc(),
      allDay: false,
      zone: zone,
    );
  }

  static tz.Location _zone(String? tzid, tz.Location local) {
    if (tzid == null) return local;
    try {
      return tz.getLocation(tzid);
    } on Object {
      return local;
    }
  }

  static final RegExp _durationPattern = RegExp(
    r'^([+-])?P(?:(\d+)W)?(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$',
  );

  /// Signed minutes of an iCalendar duration; `null` when malformed.
  static int? _parseDuration(String value) {
    final m = _durationPattern.firstMatch(value.trim());
    if (m == null) return null;
    int part(int i) => int.tryParse(m[i] ?? '') ?? 0;
    final minutes =
        part(2) * 7 * 24 * 60 +
        part(3) * 24 * 60 +
        part(4) * 60 +
        part(5) +
        part(6) ~/ 60;
    return m[1] == '-' ? -minutes : minutes;
  }

  static String _unescape(String text) {
    final out = StringBuffer();
    for (var i = 0; i < text.length; i++) {
      final c = text[i];
      if (c == r'\' && i + 1 < text.length) {
        final n = text[++i];
        out.write(switch (n) {
          'n' || 'N' => '\n',
          _ => n,
        });
      } else {
        out.write(c);
      }
    }
    return out.toString();
  }
}

/// One content line: `NAME;PARAM=VALUE:value`.
class _Line {
  const new(this.name, this.params, this.value);

  final String name;
  final Map<String, String> params;
  final String value;

  _Line withValue(String v) => _Line(name, params, v);

  static _Line? parse(String line) {
    // The value starts at the first colon outside a quoted parameter.
    var quoted = false;
    var colon = -1;
    for (var i = 0; i < line.length; i++) {
      final c = line[i];
      if (c == '"') quoted = !quoted;
      if (c == ':' && !quoted) {
        colon = i;
        break;
      }
    }
    if (colon < 0) return null;
    final head = line.substring(0, colon).split(';');
    final params = <String, String>{};
    for (final p in head.skip(1)) {
      final eq = p.indexOf('=');
      if (eq < 0) continue;
      params[p.substring(0, eq).toUpperCase()] = p
          .substring(eq + 1)
          .replaceAll('"', '');
    }
    return _Line(head.first.toUpperCase(), params, line.substring(colon + 1));
  }
}
