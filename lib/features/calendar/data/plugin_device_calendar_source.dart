import 'package:device_calendar_plus/device_calendar_plus.dart';
import 'package:dijital_dunyam/features/calendar/domain/device_calendar.dart';
import 'package:flutter/foundation.dart';

/// [DeviceCalendarSource] on device_calendar_plus (Android; iOS later).
class PluginDeviceCalendarSource implements DeviceCalendarSource {
  DeviceCalendar get _plugin => DeviceCalendar.instance;

  @override
  bool get isAvailable => true;

  static DeviceCalendarAccess _map(CalendarPermissionStatus status) =>
      switch (status) {
        CalendarPermissionStatus.granted => DeviceCalendarAccess.granted,
        CalendarPermissionStatus.denied ||
        CalendarPermissionStatus.restricted => DeviceCalendarAccess.denied,
        CalendarPermissionStatus.writeOnly ||
        CalendarPermissionStatus.notDetermined => DeviceCalendarAccess.notAsked,
      };

  @override
  Future<DeviceCalendarAccess> access() async =>
      _map(await _plugin.hasPermissions());

  @override
  Future<DeviceCalendarAccess> request() async =>
      _map(await _plugin.requestPermissions());

  @override
  Future<List<PhoneCalendar>> calendars() async => [
    for (final c in await _plugin.listCalendars())
      if (!c.hidden)
        PhoneCalendar(
          id: c.id,
          name: c.name,
          account: c.accountName,
          color: parseHex(c.colorHex),
          isLocal: c.accountType == 'LOCAL',
        ),
  ];

  @override
  Future<List<DeviceEvent>> eventsBetween(DateTime from, DateTime to) async {
    final calendars = {
      for (final c in await _plugin.listCalendars())
        if (!c.hidden) c.id: c,
    };
    final events = await _plugin.listEvents(
      from,
      to,
      calendarIds: calendars.keys.toList(),
    );
    return [
      for (final e in events)
        DeviceEvent(
          id: e.instanceId,
          title: e.title,
          start: e.isAllDay
              ? DateTime.utc(
                  e.startDate.year,
                  e.startDate.month,
                  e.startDate.day,
                )
              : e.startDate.toUtc(),
          end: e.isAllDay
              ? DateTime.utc(e.endDate.year, e.endDate.month, e.endDate.day)
              : e.endDate.toUtc(),
          isAllDay: e.isAllDay,
          color: parseHex(e.colorHex ?? calendars[e.calendarId]?.colorHex),
          calendarId: e.calendarId,
        ),
    ];
  }

  @override
  Future<void> open(String id) => _plugin.showEventModal(id);

  @override
  Future<void> openSettings() => _plugin.openAppSettings();

  /// `#RRGGBB` / `#AARRGGBB` → ARGB.
  @visibleForTesting
  static int? parseHex(String? hex) {
    if (hex == null) return null;
    final digits = hex.replaceFirst('#', '');
    final value = int.tryParse(digits, radix: 16);
    if (value == null) return null;
    return switch (digits.length) {
      6 => 0xFF000000 | value,
      8 => value,
      _ => null,
    };
  }
}

/// Platforms without a phone calendar.
class NoDeviceCalendarSource implements DeviceCalendarSource {
  const new();

  @override
  bool get isAvailable => false;

  @override
  Future<DeviceCalendarAccess> access() async => DeviceCalendarAccess.denied;

  @override
  Future<DeviceCalendarAccess> request() async => DeviceCalendarAccess.denied;

  @override
  Future<List<PhoneCalendar>> calendars() async => const [];

  @override
  Future<List<DeviceEvent>> eventsBetween(DateTime from, DateTime to) async =>
      const [];

  @override
  Future<void> open(String id) async {}

  @override
  Future<void> openSettings() async {}
}
