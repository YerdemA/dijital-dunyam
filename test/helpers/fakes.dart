import 'dart:async';
import 'dart:typed_data';

import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/notifications/notification_scheduler.dart';
import 'package:dijital_dunyam/core/notifications/reminder_occurrence.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder_repository.dart';
import 'package:dijital_dunyam/core/sharing/image_exporter.dart';
import 'package:dijital_dunyam/features/lists/data/cover_store.dart';
import 'package:dijital_dunyam/features/settings/domain/appearance_settings.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';
import 'package:flutter/widgets.dart';

/// Records what would be handed to the OS.
class FakeNotificationScheduler implements NotificationScheduler {
  new({
    this.permissionState = NotificationPermission.granted,
    this.grantOnRequest = true,
    this.exact,
  });

  NotificationPermission permissionState;
  bool grantOnRequest;
  bool? exact;

  /// Currently "scheduled in the OS": id -> occurrence.
  final Map<int, ReminderOccurrence> scheduled = {};
  final List<int> cancelledIds = [];
  int scheduleCalls = 0;
  int permissionRequests = 0;

  /// Returned once by [takeLaunchAction].
  String? launchAction;

  /// Source keys whose scheduling throws (simulates OS rejection).
  final Set<String> failingKeys = {};

  @override
  Future<void> initialize() async {}

  @override
  Future<String?> takeLaunchAction() async {
    final action = launchAction;
    launchAction = null;
    return action;
  }

  @override
  Future<NotificationPermission> permission() async => permissionState;

  @override
  Future<NotificationPermission> requestPermission() async {
    permissionRequests++;
    if (grantOnRequest) permissionState = NotificationPermission.granted;
    return permissionState;
  }

  @override
  Future<bool?> canScheduleExact() async => exact;

  @override
  Future<bool?> requestExactPermission() async => exact = true;

  @override
  Future<void> schedule(ReminderOccurrence occurrence) async {
    scheduleCalls++;
    if (failingKeys.contains(occurrence.sourceKey)) {
      throw ArgumentError('cannot schedule notifications in the past');
    }
    scheduled[occurrence.id] = occurrence;
  }

  @override
  Future<void> cancel(int id) async {
    cancelledIds.add(id);
    scheduled.remove(id);
  }

  @override
  Future<Map<int, String?>> pending() async => {
    for (final e in scheduled.entries) e.key: e.value.fingerprint,
  };
}

/// In-memory [ReminderRepository] for widget tests (no SQLite needed).
class InMemoryReminderRepository implements ReminderRepository {
  final Map<String, Reminder> _items = {};
  final Set<String> _deleted = {};
  final _changes = StreamController<void>.broadcast();
  var _nextId = 0;

  List<Reminder> get _alive => [
    for (final r in _items.values)
      if (!_deleted.contains(r.id)) r,
  ];

  @override
  Stream<List<Reminder>> watchAll() async* {
    yield _alive;
    await for (final _ in _changes.stream) {
      yield _alive;
    }
  }

  @override
  Future<List<Reminder>> getAll() async => _alive;

  @override
  Future<Reminder?> getById(String id) async =>
      _deleted.contains(id) ? null : _items[id];

  @override
  Future<List<Reminder>> getStandaloneBetween(
    DateTime fromUtc,
    DateTime toUtc,
  ) async => [
    for (final r in _alive)
      if (r.sourceType == ReminderSourceType.standalone &&
          r.fireAt != null &&
          !r.fireAt!.isBefore(fromUtc) &&
          !r.fireAt!.isAfter(toUtc))
        r,
  ];

  @override
  Future<Reminder> create({
    required ReminderSourceType sourceType,
    String? sourceId,
    int minutesBefore = 0,
    DateTime? fireAt,
    String? title,
    String? body,
  }) async {
    final now = nowUtc();
    final r = Reminder(
      id: 'r${_nextId++}',
      sourceType: sourceType,
      sourceId: sourceId,
      minutesBefore: minutesBefore,
      fireAt: fireAt?.toUtc(),
      title: title,
      body: body,
      createdAt: now,
      updatedAt: now,
    );
    _items[r.id] = r;
    _changes.add(null);
    return r;
  }

  @override
  Future<void> update(Reminder reminder) async {
    _items[reminder.id] = reminder.copyWith(updatedAt: nowUtc());
    _changes.add(null);
  }

  @override
  Future<void> delete(String id) async {
    _deleted.add(id);
    _changes.add(null);
  }

  @override
  Future<void> restore(String id) async {
    _deleted.remove(id);
    _changes.add(null);
  }
}

/// In-memory [SettingsRepository]; [saved] records every write.
class InMemorySettingsRepository implements SettingsRepository {
  /// [onboardingDone] defaults to `true` so app tests start on the tabs.
  new({AppearanceSettings? appearance, bool onboardingDone = true})
    : appearance = appearance ?? AppearanceSettings.defaults,
      flags = {SettingsFlag.onboardingDone: onboardingDone};

  AppearanceSettings appearance;
  final List<AppearanceSettings> saved = [];
  final Map<SettingsFlag, bool> flags;

  @override
  Future<bool> loadFlag(SettingsFlag flag) async => flags[flag] ?? false;

  @override
  Future<void> saveFlag(SettingsFlag flag, {bool value = true}) async =>
      flags[flag] = value;

  @override
  Future<AppearanceSettings> loadAppearance() async => appearance;

  @override
  Future<void> saveAppearance(AppearanceSettings settings) async {
    appearance = settings;
    saved.add(settings);
  }
}

/// Cover store without files: [pickAndStore] returns [nextPick] (or throws
/// when [failPick]); covers render as initials.
class FakeCoverStore implements CoverStore {
  String? nextPick;
  bool failPick = false;
  final List<String> deleted = [];

  @override
  Future<void> init() async {}

  @override
  Future<String?> pickAndStore() async {
    if (failPick) throw StateError('picker failed');
    return nextPick;
  }

  @override
  Future<void> delete(String fileName) async => deleted.add(fileName);

  @override
  ImageProvider? image(String fileName) => null;
}

/// [ImageExporter] that keeps what it was given.
class FakeImageExporter implements ImageExporter {
  new({this.savesToFile = false});

  @override
  final bool savesToFile;

  /// Next result of [export].
  ImageExportResult result = ImageExportResult.shared;

  final List<({Uint8List png, String fileName})> exports = [];

  @override
  Future<ImageExportResult> export(
    Uint8List png, {
    required String fileName,
    required String dialogTitle,
  }) async {
    exports.add((png: png, fileName: fileName));
    return result;
  }
}
