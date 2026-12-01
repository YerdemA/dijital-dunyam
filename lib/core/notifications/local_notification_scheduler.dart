import 'package:dijital_dunyam/core/notifications/notification_scheduler.dart';
import 'package:dijital_dunyam/core/notifications/reminder_occurrence.dart';
import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

/// Localized strings the OS shows outside the app UI.
@immutable
class NotificationStrings {
  const new({
    required this.appName,
    required this.channelName,
    required this.channelDescription,
  });

  final String appName;
  final String channelName;
  final String channelDescription;
}

/// Windows toast identity (not a secret; must stay stable forever, otherwise
/// Windows treats it as a different app).
abstract final class WindowsNotificationIdentity {
  static const String appUserModelId = 'Yerdema.DijitalDunyam';
  static const String guid = '4a7699c2-4a28-46af-bcb0-121a80abc736';
}

/// [NotificationScheduler] backed by flutter_local_notifications.
///
/// * Android: exact alarms when allowed, otherwise inexact (may be a few
///   minutes late). Reboot restore is done by the plugin's boot receiver.
/// * Windows: scheduled toasts are handed to the OS. Without MSIX identity,
///   already *shown* toasts cannot be removed, but scheduled ones can.
// TODO(ios): add DarwinInitializationSettings and request permission there.
// TODO(macos): same as iOS.
class LocalNotificationScheduler implements NotificationScheduler {
  new({required this.strings, FlutterLocalNotificationsPlugin? plugin})
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String _channelId = 'reminders';

  final NotificationStrings strings;
  final FlutterLocalNotificationsPlugin _plugin;
  Future<void>? _init;

  /// Fingerprints scheduled by this process. Windows' pending list returns
  /// ids only (no payload), so without this every sync would reschedule
  /// everything. After an app restart the first sync reschedules once.
  final Map<int, String> _fingerprints = {};

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<void> initialize() => _init ??= _initialize();

  Future<void> _initialize() async {
    tzdata.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } on Object catch (e) {
      // Scheduling converts absolute UTC instants, so the result stays
      // correct even if the local zone cannot be resolved.
      debugPrint('Local timezone unavailable, using UTC: $e');
      tz.setLocalLocation(tz.UTC);
    }

    await _plugin.initialize(
      settings: InitializationSettings(
        android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
        windows: WindowsInitializationSettings(
          appName: strings.appName,
          appUserModelId: WindowsNotificationIdentity.appUserModelId,
          guid: WindowsNotificationIdentity.guid,
        ),
      ),
    );

    await _android?.createNotificationChannel(
      AndroidNotificationChannel(
        _channelId,
        strings.channelName,
        description: strings.channelDescription,
        importance: Importance.high,
      ),
    );
  }

  @override
  Future<NotificationPermission> permission() async {
    await initialize();
    if (AppPlatform.isAndroid) {
      final enabled = await _android?.areNotificationsEnabled();
      return enabled ?? false
          ? NotificationPermission.granted
          : NotificationPermission.denied;
    }
    // Windows: no runtime prompt; the user controls it in system settings.
    return NotificationPermission.granted;
  }

  @override
  Future<NotificationPermission> requestPermission() async {
    await initialize();
    if (AppPlatform.isAndroid) {
      final granted = await _android?.requestNotificationsPermission();
      return granted ?? false
          ? NotificationPermission.granted
          : NotificationPermission.denied;
    }
    return await permission();
  }

  @override
  Future<bool?> canScheduleExact() async {
    if (!AppPlatform.isAndroid) return null;
    await initialize();
    return await _android?.canScheduleExactNotifications();
  }

  @override
  Future<bool?> requestExactPermission() async {
    if (!AppPlatform.isAndroid) return null;
    await initialize();
    return await _android?.requestExactAlarmsPermission();
  }

  @override
  Future<void> schedule(ReminderOccurrence occurrence) async {
    await initialize();
    final exact = await canScheduleExact() ?? true;
    await _plugin.zonedSchedule(
      id: occurrence.id,
      scheduledDate: tz.TZDateTime.from(occurrence.fireAtUtc, tz.local),
      title: occurrence.title,
      body: occurrence.body,
      payload: occurrence.fingerprint,
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          _channelId,
          strings.channelName,
          channelDescription: strings.channelDescription,
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
        ),
        windows: const WindowsNotificationDetails(),
      ),
    );
    _fingerprints[occurrence.id] = occurrence.fingerprint;
  }

  @override
  Future<void> cancel(int id) async {
    await initialize();
    await _plugin.cancel(id: id);
    _fingerprints.remove(id);
  }

  @override
  Future<Map<int, String?>> pending() async {
    await initialize();
    final requests = await _plugin.pendingNotificationRequests();
    return {for (final r in requests) r.id: r.payload ?? _fingerprints[r.id]};
  }
}
