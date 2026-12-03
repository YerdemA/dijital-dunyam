import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:dijital_dunyam/features/calendar/data/plugin_device_calendar_source.dart';
import 'package:dijital_dunyam/features/calendar/domain/device_calendar.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_view.dart';
import 'package:dijital_dunyam/features/settings/data/settings_providers.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:timezone/timezone.dart' as tz;

part 'device_calendar_providers.g.dart';

@Riverpod(keepAlive: true)
DeviceCalendarSource deviceCalendarSource(Ref ref) =>
    AppPlatform.supportsDeviceCalendar
    ? PluginDeviceCalendarSource()
    : const NoDeviceCalendarSource();

/// Whether the phone's calendar is shown, and whether the user was asked.
@immutable
class DeviceCalendarSettings {
  const new({
    required this.available,
    required this.asked,
    required this.shown,
  });

  static const DeviceCalendarSettings unavailable = DeviceCalendarSettings(
    available: false,
    asked: true,
    shown: false,
  );

  final bool available;
  final bool asked;
  final bool shown;

  /// The calendar invites the user to turn it on.
  bool get shouldAsk => available && !asked;

  @override
  bool operator ==(Object other) =>
      other is DeviceCalendarSettings &&
      other.available == available &&
      other.asked == asked &&
      other.shown == shown;

  @override
  int get hashCode => Object.hash(available, asked, shown);
}

/// The user's answer to "show the phone's calendar here?" (opt-in; asked once
/// on the calendar, changeable in Settings).
@Riverpod(keepAlive: true)
class DeviceCalendarController extends _$DeviceCalendarController {
  @override
  Future<DeviceCalendarSettings> build() async {
    final source = ref.watch(deviceCalendarSourceProvider);
    if (!source.isAvailable) return DeviceCalendarSettings.unavailable;
    final settings = ref.read(settingsRepositoryProvider);
    final asked = await settings.loadFlag(SettingsFlag.deviceCalendarAsked);
    var shown = await settings.loadFlag(SettingsFlag.deviceCalendarShown);
    // Permission taken back in the system settings.
    if (shown && await source.access() != DeviceCalendarAccess.granted) {
      shown = false;
    }
    return DeviceCalendarSettings(available: true, asked: asked, shown: shown);
  }

  /// Asks for the permission and shows the calendar when granted. Returns
  /// the access (denied: only the app settings can grant it now).
  Future<DeviceCalendarAccess> show() async {
    final source = ref.read(deviceCalendarSourceProvider);
    final access = await source.request();
    await _save(shown: access == DeviceCalendarAccess.granted);
    return access;
  }

  Future<void> hide() => _save(shown: false);

  Future<void> _save({required bool shown}) async {
    final settings = ref.read(settingsRepositoryProvider);
    await settings.saveFlag(SettingsFlag.deviceCalendarAsked);
    await settings.saveFlag(SettingsFlag.deviceCalendarShown, value: shown);
    state = AsyncData(
      DeviceCalendarSettings(available: true, asked: true, shown: shown),
    );
  }
}

/// Phone calendar events on the 42 grid days of [month], by day (empty when
/// not shown). Re-read when the calendar is opened again.
@riverpod
Future<Map<DateTime, List<DeviceEvent>>> monthDeviceEvents(
  Ref ref,
  DateTime month,
) async {
  final settings = await ref.watch(deviceCalendarControllerProvider.future);
  if (!settings.shown) return const {};
  final zone = tz.local;
  final days = CalendarView.gridDays(month);
  final from = CalendarView.startOf(days.first, zone);
  final to = CalendarView.startOf(CalendarView.addDays(days.last, 1), zone);
  final hidden = await ref.watch(hiddenPhoneCalendarsProvider.future);
  final List<DeviceEvent> events;
  try {
    events = await ref
        .watch(deviceCalendarSourceProvider)
        .eventsBetween(from, to);
  } on Object catch (e) {
    debugPrint('Phone calendar not read: $e');
    return const {};
  }
  return DeviceEvents.byDay(
    DeviceEvents.distinct([
      for (final e in events)
        if (!hidden.contains(e.calendarId)) e,
    ]),
    days,
    zone,
  );
}

/// The phone's calendars, for choosing which ones to show (empty when the
/// phone calendar is off).
@riverpod
Future<List<PhoneCalendar>> phoneCalendars(Ref ref) async {
  final settings = await ref.watch(deviceCalendarControllerProvider.future);
  if (!settings.shown) return const [];
  try {
    return await ref.watch(deviceCalendarSourceProvider).calendars();
  } on Object catch (e) {
    debugPrint('Phone calendars not read: $e');
    return const [];
  }
}

/// Phone calendars the user turned off (device-local setting).
@Riverpod(keepAlive: true)
class HiddenPhoneCalendars extends _$HiddenPhoneCalendars {
  @override
  Future<Set<String>> build() =>
      ref.read(settingsRepositoryProvider).loadHiddenPhoneCalendars();

  Future<void> setShown(String id, {required bool shown}) async {
    final current = await future;
    final next = {...current};
    if (shown) {
      next.remove(id);
    } else {
      next.add(id);
    }
    state = AsyncData(next);
    await ref.read(settingsRepositoryProvider).saveHiddenPhoneCalendars(next);
  }
}

abstract final class DeviceEvents {
  /// Drops copies of the same event: an account's holiday calendar is often
  /// added on several accounts, so each holiday comes once per account.
  /// Same title, all-day flag, start and end = the same event; the first
  /// one is kept.
  static List<DeviceEvent> distinct(List<DeviceEvent> events) {
    final seen = <(String, bool, DateTime, DateTime)>{};
    return [
      for (final e in events)
        if (seen.add((
          e.title.trim().toLowerCase(),
          e.isAllDay,
          e.start,
          e.end,
        )))
          e,
    ];
  }

  /// Groups [events] onto [days] (floating dates). Timed events appear on
  /// every local day they overlap; all-day events on their dates.
  static Map<DateTime, List<DeviceEvent>> byDay(
    List<DeviceEvent> events,
    List<DateTime> days,
    tz.Location zone,
  ) {
    final result = <DateTime, List<DeviceEvent>>{};
    for (final day in days) {
      final dayStart = CalendarView.startOf(day, zone);
      final dayEnd = CalendarView.startOf(CalendarView.addDays(day, 1), zone);
      for (final e in events) {
        final bool overlaps;
        if (e.isAllDay) {
          final d = DateTime.utc(day.year, day.month, day.day);
          overlaps = !d.isBefore(e.start) && d.isBefore(e.end);
        } else {
          overlaps =
              e.start.isBefore(dayEnd) &&
              (e.end.isAfter(dayStart) || e.start == dayStart);
        }
        if (overlaps) result.putIfAbsent(day, () => []).add(e);
      }
    }
    for (final list in result.values) {
      list.sort((a, b) {
        if (a.isAllDay != b.isAllDay) return a.isAllDay ? -1 : 1;
        return a.start.compareTo(b.start);
      });
    }
    return result;
  }
}
