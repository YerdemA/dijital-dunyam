import 'package:dijital_dunyam/core/utils/time_zones.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/calendar/domain/event_recurrence.dart';
import 'package:dijital_dunyam/features/calendar/domain/recurrence_spec.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  setUpAll(TimeZones.initDatabase);

  test('round trip of every supported shape', () {
    final specs = [
      const RecurrenceSpec(frequency: RecurrenceFrequency.daily),
      const RecurrenceSpec(frequency: RecurrenceFrequency.daily, interval: 3),
      const RecurrenceSpec(
        frequency: RecurrenceFrequency.weekly,
        weekdays: {DateTime.wednesday, DateTime.monday},
      ),
      const RecurrenceSpec(
        frequency: RecurrenceFrequency.monthly,
        end: RecurrenceEnd.count,
        count: 10,
      ),
      RecurrenceSpec(
        frequency: RecurrenceFrequency.yearly,
        interval: 2,
        end: RecurrenceEnd.until,
        until: DateTime.utc(2030, 1, 31),
      ),
    ];
    for (final spec in specs) {
      final rrule = spec.toRrule();
      expect(EventRecurrence.isValid(rrule), isTrue, reason: rrule);
      expect(RecurrenceSpec.tryParse(rrule), spec, reason: rrule);
    }
    expect(specs[2].toRrule(), 'RRULE:FREQ=WEEKLY;BYDAY=MO,WE');
    expect(
      specs[4].toRrule(),
      'RRULE:FREQ=YEARLY;INTERVAL=2;UNTIL=20300131T235959Z',
    );
  });

  test('rules outside the form subset are not parsed', () {
    for (final rrule in [
      'RRULE:FREQ=MONTHLY;BYMONTHDAY=15',
      'RRULE:FREQ=MONTHLY;BYDAY=1MO',
      'RRULE:FREQ=HOURLY',
      'RRULE:FREQ=DAILY;BYDAY=MO',
      'RRULE:FREQ=DAILY;COUNT=2;UNTIL=20300101T000000Z',
      'garbage',
    ]) {
      expect(RecurrenceSpec.tryParse(rrule), isNull, reason: rrule);
    }
  });

  test('UNTIL includes the whole last day', () {
    final start = DateTime.utc(2026, 12, 1, 18); // 18:00 UTC zone
    final event = Event(
      id: 'e',
      title: 't',
      allDay: false,
      start: start,
      end: start.add(const Duration(hours: 1)),
      timeZone: 'UTC',
      createdAt: start,
      updatedAt: start,
      rrule: RecurrenceSpec(
        frequency: RecurrenceFrequency.daily,
        end: RecurrenceEnd.until,
        until: DateTime.utc(2026, 12, 3),
      ).toRrule(),
    );
    final list = EventRecurrence.between(
      event,
      DateTime.utc(2026, 11),
      DateTime.utc(2027),
    );
    expect(list.map((o) => o.start.day), [1, 2, 3]);
  });
}
