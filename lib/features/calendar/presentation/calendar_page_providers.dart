import 'package:dijital_dunyam/features/calendar/data/calendar_providers.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/calendar/domain/event_recurrence.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_view.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:timezone/timezone.dart' as tz;

part 'calendar_page_providers.g.dart';

/// Occurrences on the 42 grid days of [month] (a floating month start),
/// grouped by day in the device zone; updates with every event change.
@riverpod
Stream<Map<DateTime, List<EventOccurrence>>> monthOccurrences(
  Ref ref,
  DateTime month,
) {
  final zone = tz.local;
  final days = CalendarView.gridDays(month);
  final from = CalendarView.startOf(days.first, zone);
  final to = CalendarView.startOf(CalendarView.addDays(days.last, 1), zone);
  return ref.watch(eventRepositoryProvider).watchEventsBetween(from, to).map((
    events,
  ) {
    final all = CalendarView.byDay(
      EventRecurrence.allBetween(events, from, to, viewer: zone),
      zone,
    );
    // Spill-over of long events outside the grid is not needed.
    return {for (final day in days) day: ?all[day]};
  });
}
