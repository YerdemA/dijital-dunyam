import 'package:flutter/foundation.dart';

/// Permission to read the phone's calendar.
enum DeviceCalendarAccess {
  granted,

  /// The system will not ask again: only the app settings can grant it.
  denied,

  /// Never asked, or asking is still possible.
  notAsked,
}

/// An event from the phone's own calendar (read only, never stored or
/// synced).
@immutable
class DeviceEvent {
  const new({
    required this.id,
    required this.title,
    required this.start,
    required this.end,
    required this.isAllDay,
    this.color,
    this.calendarId,
  });

  /// Occurrence id (opens the phone's own event screen).
  final String id;
  final String title;

  /// UTC; for all-day events the UTC midnight of the first day.
  final DateTime start;
  final DateTime end;
  final bool isAllDay;

  /// ARGB of the event's calendar, when known.
  final int? color;

  /// The phone calendar it belongs to ([PhoneCalendar.id]).
  final String? calendarId;

  @override
  bool operator ==(Object other) =>
      other is DeviceEvent &&
      other.id == id &&
      other.title == title &&
      other.start == start &&
      other.end == end &&
      other.isAllDay == isAllDay &&
      other.color == color &&
      other.calendarId == calendarId;

  @override
  int get hashCode =>
      Object.hash(id, title, start, end, isAllDay, color, calendarId);
}

/// One of the phone's calendars (an account can have several, e.g. its own
/// and a holiday calendar).
@immutable
class PhoneCalendar {
  const new({
    required this.id,
    required this.name,
    this.account,
    this.color,
    this.isLocal = false,
  });

  final String id;

  /// Display name as the phone stores it.
  final String name;

  /// Account it syncs with (an e-mail address), when any.
  final String? account;

  /// ARGB, when known.
  final int? color;

  /// Stored only on this phone (no account).
  final bool isLocal;

  @override
  bool operator ==(Object other) =>
      other is PhoneCalendar &&
      other.id == id &&
      other.name == name &&
      other.account == account &&
      other.color == color &&
      other.isLocal == isLocal;

  @override
  int get hashCode => Object.hash(id, name, account, color, isLocal);
}

/// The phone's calendar (Android). Never written to.
abstract interface class DeviceCalendarSource {
  /// Whether this platform has a phone calendar to show.
  bool get isAvailable;

  Future<DeviceCalendarAccess> access();

  /// Shows the system dialog when possible.
  Future<DeviceCalendarAccess> request();

  /// The phone's visible calendars.
  Future<List<PhoneCalendar>> calendars();

  /// Events overlapping [from]–[to] (UTC), recurring ones expanded.
  Future<List<DeviceEvent>> eventsBetween(DateTime from, DateTime to);

  /// Opens the event in the phone's calendar app.
  Future<void> open(String id);

  Future<void> openSettings();
}
