import 'dart:convert';
import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/features/calendar/data/ics_codec.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/calendar/domain/event_repository.dart';
import 'package:timezone/timezone.dart' as tz;

/// What an import did.
class IcsImportResult {
  const new({
    required this.added,
    required this.duplicates,
    required this.skipped,
  });

  final int added;

  /// Already in the calendar (same title, start and all-day flag).
  final int duplicates;

  /// Not usable (see [IcsReadResult.skipped]) or rejected by the
  /// repository.
  final int skipped;
}

/// Exports every event to an `.ics` file and imports one.
class CalendarTransfer {
  const new(this._events);

  final EventRepository _events;

  static final DateTime _first = DateTime.utc(1900);
  static final DateTime _last = DateTime.utc(3000);

  /// Every event (series as rules), UTF-8 iCalendar.
  Future<({Uint8List bytes, int count})> export() async {
    final events = await _events.getEventsBetween(_first, _last);
    final text = IcsCodec.encode(events, now: clock.now());
    return (bytes: utf8.encode(text), count: events.length);
  }

  /// Adds the events of an iCalendar file; ones already here are skipped,
  /// so importing the same file twice adds nothing. Throws
  /// [IcsFormatException] for a file that is not a calendar.
  Future<IcsImportResult> import(Uint8List bytes, {tz.Location? viewer}) async {
    final read = IcsCodec.decode(
      utf8.decode(bytes, allowMalformed: true),
      viewer: viewer,
    );
    final existing = {
      for (final e in await _events.getEventsBetween(_first, _last)) _key(e),
    };
    var added = 0;
    var duplicates = 0;
    var skipped = read.skipped;
    for (final e in read.events) {
      final key = (e.title, e.allDay, e.start);
      if (!existing.add(key)) {
        duplicates++;
        continue;
      }
      try {
        final created = await _events.createEvent(
          title: e.title,
          allDay: e.allDay,
          start: e.start,
          end: e.end,
          timeZone: e.timeZone,
          rrule: e.rrule,
          note: e.note,
          reminderMinutes: e.reminderMinutes,
        );
        if (e.exDates.isNotEmpty) {
          await _events.updateEvent(created.copyWith(exDates: e.exDates));
        }
        added++;
      } on Object {
        // Rejected by the repository's checks (e.g. a bad date range).
        skipped++;
      }
    }
    return IcsImportResult(
      added: added,
      duplicates: duplicates,
      skipped: skipped,
    );
  }

  static (String, bool, DateTime) _key(Event e) =>
      (e.title, e.allDay, e.start.toUtc());
}
