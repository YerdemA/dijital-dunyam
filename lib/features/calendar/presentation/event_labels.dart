import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_palette.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/calendar/domain/device_calendar.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/calendar/domain/recurrence_spec.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

extension EventColorTheme on EventColor? {
  /// Dot / bar color; `null` → the calendar accent of the current theme.
  Color resolve(BuildContext context) {
    final self = this;
    return self == null
        ? context.colors.calendar
        : AppPalette.eventHues[self.name]!;
  }

  String label(AppLocalizations l10n) => switch (this) {
    null => l10n.eventColorDefault,
    EventColor.blue => l10n.noteColorBlue,
    EventColor.teal => l10n.noteColorTeal,
    EventColor.green => l10n.noteColorGreen,
    EventColor.yellow => l10n.noteColorYellow,
    EventColor.orange => l10n.noteColorOrange,
    EventColor.red => l10n.noteColorRed,
    EventColor.pink => l10n.noteColorPink,
    EventColor.purple => l10n.noteColorPurple,
  };
}

/// Localized date / time texts of the calendar.
abstract final class EventLabels {
  static String time(AppLocalizations l10n, DateTime local) =>
      DateFormat.Hm(l10n.localeName).format(local);

  /// "Aralık 2026".
  static String month(AppLocalizations l10n, DateTime month) =>
      DateFormat.yMMMM(l10n.localeName).format(_wall(month));

  /// "10 Ara 2026 Per" (form date buttons).
  static String date(AppLocalizations l10n, DateTime day) =>
      DateFormat.yMMMEd(l10n.localeName).format(_wall(day));

  /// "10 Aralık Perşembe" (agenda header).
  static String dayTitle(AppLocalizations l10n, DateTime day) =>
      DateFormat.MMMMEEEEd(l10n.localeName).format(_wall(day));

  /// Short weekday names, Monday first ("Pzt" ... "Paz").
  static List<String> weekdays(AppLocalizations l10n) {
    final format = DateFormat.E(l10n.localeName);
    // 2024-01-01 was a Monday.
    return [
      for (var i = 0; i < 7; i++) format.format(DateTime(2024, 1, 1 + i)),
    ];
  }

  /// Agenda subtitle: "Tüm gün" or "09:00 – 10:00" (with dates when the
  /// occurrence does not start / end on [day]).
  static String occurrenceTime(
    AppLocalizations l10n,
    EventOccurrence o,
    DateTime day,
    tz.Location zone,
  ) {
    if (o.event.allDay) return l10n.eventAllDay;
    String part(DateTime utc) {
      final local = tz.TZDateTime.from(utc, zone);
      final sameDay =
          local.year == day.year &&
          local.month == day.month &&
          local.day == day.day;
      return sameDay
          ? time(l10n, local)
          : DateFormat.MMMd(l10n.localeName).add_Hm().format(local);
    }

    if (o.start == o.end) return part(o.start);
    return l10n.eventTimeRange(part(o.start), part(o.end));
  }

  /// "Telefon takvimi · 14:00 – 15:00" for a phone calendar event.
  static String deviceEventTime(
    AppLocalizations l10n,
    DeviceEvent e,
    DateTime day,
    tz.Location zone,
  ) {
    if (e.isAllDay) return l10n.deviceCalendarEventLabel(l10n.eventAllDay);
    String part(DateTime utc) {
      final local = tz.TZDateTime.from(utc, zone);
      final sameDay =
          local.year == day.year &&
          local.month == day.month &&
          local.day == day.day;
      return sameDay
          ? time(l10n, local)
          : DateFormat.MMMd(l10n.localeName).add_Hm().format(local);
    }

    final when = e.start == e.end
        ? part(e.start)
        : l10n.eventTimeRange(part(e.start), part(e.end));
    return l10n.deviceCalendarEventLabel(when);
  }

  /// Summary of a rule: "Her hafta: Pzt, Çar, 10 kez".
  static String recurrence(AppLocalizations l10n, String? rrule) {
    if (rrule == null) return l10n.recurrenceNone;
    final spec = RecurrenceSpec.tryParse(rrule);
    return spec == null ? l10n.recurrenceCustom : recurrenceSpec(l10n, spec);
  }

  static String recurrenceSpec(AppLocalizations l10n, RecurrenceSpec spec) {
    var text = frequency(l10n, spec.frequency, spec.interval);
    if (spec.frequency == RecurrenceFrequency.weekly &&
        spec.weekdays.isNotEmpty) {
      final names = weekdays(l10n);
      final days = (spec.weekdays.toList()..sort())
          .map((d) => names[d - 1])
          .join(', ');
      text = l10n.recurrenceOnDays(text, days);
    }
    return switch (spec.end) {
      RecurrenceEnd.never => text,
      RecurrenceEnd.until => l10n.recurrenceUntil(text, _wall(spec.until!)),
      RecurrenceEnd.count => l10n.recurrenceCount(text, spec.count!),
    };
  }

  static String frequency(
    AppLocalizations l10n,
    RecurrenceFrequency frequency,
    int interval,
  ) => switch (frequency) {
    RecurrenceFrequency.daily => l10n.recurrenceDaily(interval),
    RecurrenceFrequency.weekly => l10n.recurrenceWeekly(interval),
    RecurrenceFrequency.monthly => l10n.recurrenceMonthly(interval),
    RecurrenceFrequency.yearly => l10n.recurrenceYearly(interval),
  };

  /// "10 dk önce", "1 gün önce"; all-day: "O gün, 09:00".
  static String reminder(
    AppLocalizations l10n,
    int minutes, {
    required bool allDay,
  }) {
    final String before;
    if (minutes == 0) {
      before = allDay ? l10n.reminderOnTheDay : l10n.reminderAtStart;
    } else if (minutes % (7 * 24 * 60) == 0) {
      before = l10n.reminderWeeksBefore(minutes ~/ (7 * 24 * 60));
    } else if (minutes % (24 * 60) == 0) {
      before = l10n.reminderDaysBefore(minutes ~/ (24 * 60));
    } else if (minutes % 60 == 0) {
      before = l10n.reminderHoursBefore(minutes ~/ 60);
    } else {
      before = l10n.reminderMinutesBefore(minutes);
    }
    if (!allDay || minutes % (24 * 60) != 0) return before;
    final at = time(l10n, DateTime(2000, 1, 1, EventTimes.allDayReminderHour));
    return l10n.reminderAtTime(before, at);
  }

  /// A local [DateTime] with the fields of a floating date (for formatting).
  static DateTime _wall(DateTime floating) =>
      DateTime(floating.year, floating.month, floating.day);
}
