import 'package:dijital_dunyam/core/notifications/notification_look.dart';
import 'package:dijital_dunyam/core/notifications/notification_scheduler.dart';
import 'package:dijital_dunyam/core/notifications/reminder_occurrence.dart';
import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:dijital_dunyam/core/utils/time_zones.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// Localized strings the OS shows outside the app UI.
@immutable
class NotificationStrings {
  const new({required this.appName, required this.channels});

  final String appName;

  /// One Android channel per module.
  final Map<NotificationModule, NotificationChannelText> channels;

  NotificationChannelText channel(NotificationModule module) =>
      channels[module]!;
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
  /// [onAction] receives the action id (or the payload of a tapped
  /// notification) while this isolate runs. Android delivers buttons that
  /// do not open the app to [backgroundHandler] in a background isolate; it
  /// must be a top-level `@pragma('vm:entry-point')` function.
  new({
    required this.strings,
    FlutterLocalNotificationsPlugin? plugin,
    this.onAction,
    this.backgroundHandler,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final NotificationStrings strings;
  final FlutterLocalNotificationsPlugin _plugin;
  final void Function(String action)? onAction;
  final DidReceiveBackgroundNotificationResponseCallback? backgroundHandler;
  Future<void>? _init;
  bool _launchTaken = false;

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
    // Scheduling converts absolute UTC instants, so the result stays
    // correct even if the local zone cannot be resolved (UTC fallback).
    await TimeZones.init();

    await _plugin.initialize(
      settings: InitializationSettings(
        android: const AndroidInitializationSettings('@mipmap/ic_launcher'),
        windows: WindowsInitializationSettings(
          appName: strings.appName,
          appUserModelId: WindowsNotificationIdentity.appUserModelId,
          guid: WindowsNotificationIdentity.guid,
        ),
      ),
      onDidReceiveNotificationResponse: (response) {
        final action = response.actionId ?? response.payload;
        if (action != null) onAction?.call(action);
      },
      onDidReceiveBackgroundNotificationResponse: backgroundHandler,
    );

    // One channel per module: the user can mute birthdays but keep
    // routines. Creating an existing channel only updates its texts.
    for (final module in NotificationModule.values) {
      final text = strings.channel(module);
      await _android?.createNotificationChannel(
        AndroidNotificationChannel(
          module.channelId,
          text.name,
          description: text.description,
          importance: Importance.high,
        ),
      );
    }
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
    final module = occurrence.module;
    final channel = strings.channel(module);
    final body = occurrence.body;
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
          module.channelId,
          channel.name,
          channelDescription: channel.description,
          importance: Importance.high,
          priority: Priority.high,
          category: AndroidNotificationCategory.reminder,
          icon: module.icon,
          color: module.color,
          // "Şebbo · Doğum günleri" in the header.
          subText: channel.name,
          groupKey: module.group,
          // Long details are readable when expanded.
          styleInformation: body == null
              ? null
              : BigTextStyleInformation(body, contentTitle: occurrence.title),
          actions: [
            for (final a in occurrence.actions)
              AndroidNotificationAction(a.id, a.label),
          ],
        ),
        windows: WindowsNotificationDetails(
          // Groups toasts by module in the notification center.
          header: WindowsHeader(
            id: module.group,
            title: channel.name,
            arguments: module.group,
          ),
          actions: [
            // Windows reports the pressed button's arguments as its id.
            for (final a in occurrence.actions)
              WindowsAction(content: a.label, arguments: a.id),
          ],
        ),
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
  Future<String?> takeLaunchAction() async {
    if (_launchTaken) return null;
    _launchTaken = true;
    await initialize();
    final details = await _plugin.getNotificationAppLaunchDetails();
    if (details == null || !details.didNotificationLaunchApp) return null;
    final response = details.notificationResponse;
    return response?.actionId ?? response?.payload;
  }

  @override
  Future<Map<int, String?>> pending() async {
    await initialize();
    final requests = await _plugin.pendingNotificationRequests();
    return {for (final r in requests) r.id: r.payload ?? _fingerprints[r.id]};
  }
}
