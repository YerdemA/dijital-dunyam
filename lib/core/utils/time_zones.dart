import 'package:flutter/foundation.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// IANA time zone database + the device's zone, loaded once.
///
/// Called from `main()` and from the notification scheduler (which also runs
/// in the Android background isolate). Afterwards `tz.local` is the device
/// zone (UTC if it cannot be resolved).
abstract final class TimeZones {
  static Future<void>? _init;

  static Future<void> init() => _init ??= _initialize();

  static Future<void> _initialize() async {
    initDatabase();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } on Object catch (e) {
      // Instants are stored in UTC, so data stays correct; only wall-clock
      // display and recurrence anchoring fall back to UTC.
      debugPrint('Local timezone unavailable, using UTC: $e');
      tz.setLocalLocation(tz.UTC);
    }
  }

  /// Loads only the zone database (tests; `tz.local` stays UTC).
  static void initDatabase() {
    if (_databaseLoaded) return;
    tzdata.initializeTimeZones();
    _databaseLoaded = true;
  }

  static bool _databaseLoaded = false;

  /// IANA name of the device zone (e.g. `Europe/Istanbul`).
  static String get localName => tz.local.name;

  /// The zone called [name]; the device zone when unknown (e.g. a record
  /// synced from a device with a newer zone database).
  static tz.Location location(String name) {
    try {
      return tz.getLocation(name);
    } on tz.LocationNotFoundException {
      return tz.local;
    }
  }
}
