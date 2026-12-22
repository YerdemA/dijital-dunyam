import 'dart:async';
import 'dart:typed_data';

import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/core/notifications/notification_scheduler.dart';
import 'package:dijital_dunyam/core/notifications/reminder_occurrence.dart';
import 'package:dijital_dunyam/core/platform/app_tray.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder.dart';
import 'package:dijital_dunyam/core/reminders/domain/reminder_repository.dart';
import 'package:dijital_dunyam/core/sharing/document_printer.dart';
import 'package:dijital_dunyam/core/sharing/file_exporter.dart';
import 'package:dijital_dunyam/core/sharing/file_importer.dart';
import 'package:dijital_dunyam/features/app_lock/data/biometric_auth.dart';
import 'package:dijital_dunyam/features/app_lock/domain/app_lock.dart';
import 'package:dijital_dunyam/features/auth/domain/auth.dart';
import 'package:dijital_dunyam/features/birthdays/domain/phone_contacts.dart';
import 'package:dijital_dunyam/features/calendar/data/religious_days_source.dart';
import 'package:dijital_dunyam/features/calendar/domain/device_calendar.dart';
import 'package:dijital_dunyam/features/home_widgets/data/home_widget_bridge.dart';
import 'package:dijital_dunyam/features/home_widgets/domain/home_widget_snapshot.dart';
import 'package:dijital_dunyam/features/lists/data/cover_store.dart';
import 'package:dijital_dunyam/features/projects/domain/project_cloud.dart';
import 'package:dijital_dunyam/features/settings/domain/appearance_settings.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';
import 'package:dijital_dunyam/features/sync/domain/sync.dart';
import 'package:dijital_dunyam/features/update/domain/update.dart';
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

  Set<String> hiddenPhoneCalendars = {};

  @override
  Future<Set<String>> loadHiddenPhoneCalendars() async => {
    ...hiddenPhoneCalendars,
  };

  @override
  Future<void> saveHiddenPhoneCalendars(Set<String> ids) async =>
      hiddenPhoneCalendars = {...ids};

  String? religiousDays;

  @override
  Future<String?> loadReligiousDays() async => religiousDays;

  @override
  Future<void> saveReligiousDays(String json) async => religiousDays = json;

  String? calendarMode;

  @override
  Future<String?> loadCalendarMode() async => calendarMode;

  @override
  Future<void> saveCalendarMode(String mode) async => calendarMode = mode;

  String? seenVersion;

  @override
  Future<String?> loadSeenVersion() async => seenVersion;

  @override
  Future<void> saveSeenVersion(String version) async => seenVersion = version;

  String? language;

  @override
  Future<String?> loadLanguage() async => language;

  @override
  Future<void> saveLanguage(String value) async => language = value;

  AppLockSettings appLock = AppLockSettings.off;

  @override
  Future<AppLockSettings> loadAppLock() async => appLock;

  @override
  Future<void> saveAppLock(AppLockSettings settings) async =>
      appLock = settings;
}

/// Records widget snapshots; [linkController] sends widget taps.
class FakeHomeWidgets implements HomeWidgetBridge {
  final List<HomeWidgetSnapshot> published = [];
  final StreamController<Uri?> linkController = StreamController.broadcast();
  Uri? initial;

  @override
  Future<void> publish(HomeWidgetSnapshot snapshot) async =>
      published.add(snapshot);

  @override
  Future<Uri?> initialLink() async => initial;

  @override
  Stream<Uri?> get links => linkController.stream;
}

/// Notification-area icon of the test; [supported] shows the settings.
class FakeAppTray implements AppTray {
  bool supportedHere = false;
  bool keepRunning = true;
  bool login = false;

  /// What the next launch-at-login change answers.
  bool loginWorks = true;
  AppTrayStrings? started;

  @override
  bool get supported => supportedHere;

  @override
  Future<void> start(
    AppTrayStrings strings, {
    required bool keepRunning,
  }) async {
    started = strings;
    this.keepRunning = keepRunning;
  }

  @override
  void keepRunningOnClose(bool value) => keepRunning = value;

  @override
  bool get launchAtLogin => login;

  @override
  bool setLaunchAtLogin({required bool on}) {
    if (!loginWorks) return false;
    login = on;
    return true;
  }
}

/// [BiometricAuth] whose answers the test sets.
class FakeBiometricAuth implements BiometricAuth {
  bool available = false;

  /// What the next prompt answers.
  bool passes = false;
  int prompts = 0;

  @override
  Future<bool> isAvailable() async => available;

  @override
  Future<bool> authenticate(String reason) async {
    prompts++;
    return passes;
  }
}

/// Cover store without files: [pickAndStore] returns [nextPick] (or throws
/// when [failPick]); covers render as initials.
class FakeCoverStore implements CoverStore {
  String? nextPick;
  bool failPick = false;
  final List<String> deleted = [];

  /// Stored files by name (backup read/write).
  final Map<String, Uint8List> files = {};

  /// Last-modified times for [list]; files without one count as new.
  final Map<String, DateTime> modified = {};

  @override
  Future<void> init() async {}

  @override
  Future<String?> pickAndStore() async {
    if (failPick) throw StateError('picker failed');
    return nextPick;
  }

  @override
  Future<void> delete(String fileName) async {
    deleted.add(fileName);
    files.remove(fileName);
  }

  @override
  Future<Map<String, DateTime>> list() async => {
    for (final name in files.keys)
      name: modified[name] ?? DateTime.now().toUtc(),
  };

  @override
  ImageProvider? image(String fileName) => null;

  @override
  Future<Uint8List?> read(String fileName) async => files[fileName];

  @override
  Future<void> write(String fileName, Uint8List bytes) async =>
      files.putIfAbsent(fileName, () => bytes);
}

/// [FileExporter] that keeps what it was given.
class FakeFileExporter implements FileExporter {
  new({this.savesToFile = false});

  @override
  final bool savesToFile;

  /// Next result of [export].
  FileExportResult result = FileExportResult.shared;

  final List<({Uint8List bytes, String fileName, ExportFileType type})>
  exports = [];

  @override
  Future<FileExportResult> export(
    Uint8List bytes, {
    required String fileName,
    required ExportFileType type,
    required String dialogTitle,
  }) async {
    exports.add((bytes: bytes, fileName: fileName, type: type));
    return result;
  }
}

/// [DocumentPrinter] that keeps what it was given.
class FakeDocumentPrinter implements DocumentPrinter {
  final List<({Uint8List pdf, String name})> printed = [];

  /// Thrown by [printPdf] when set.
  Exception? error;

  @override
  Future<bool> printPdf(Uint8List pdf, {required String name}) async {
    if (error case final e?) throw e;
    printed.add((pdf: pdf, name: name));
    return true;
  }
}

/// [FileImporter] that returns [next] (null = the user cancelled).
class FakeFileImporter implements FileImporter {
  Uint8List? next;
  int picks = 0;

  @override
  Future<Uint8List?> pick({required ExportFileType type}) async {
    picks++;
    return next;
  }
}

/// In-memory [AuthRepository]: [accounts] maps email → password.
class FakeAuthRepository implements AuthRepository {
  new({AuthUser? signedIn}) : _user = signedIn;

  final Map<String, String> accounts = {};

  /// Next sign in / sign up fails with this, then is cleared.
  AuthFailure? nextFailure;

  /// Completes sign in / sign up when set (to observe the busy state).
  Completer<void>? gate;

  final List<String> calls = [];

  AuthUser? _user;
  final StreamController<AuthUser?> _changes = StreamController.broadcast();

  @override
  AuthUser? get currentUser => _user;

  @override
  Stream<AuthUser?> watchUser() async* {
    yield _user;
    yield* _changes.stream;
  }

  void _set(AuthUser? user) {
    _user = user;
    _changes.add(user);
  }

  static String idFor(String email) => 'user-$email';

  Future<void> _check() async {
    await gate?.future;
    final failure = nextFailure;
    nextFailure = null;
    if (failure != null) throw AuthException(failure);
  }

  @override
  Future<AuthUser> signIn({
    required String email,
    required String password,
  }) async {
    calls.add('signIn $email');
    await _check();
    if (accounts[email] != password) {
      throw const AuthException(AuthFailure.invalidCredentials);
    }
    if (unconfirmed.contains(email)) {
      throw const AuthException(AuthFailure.emailNotConfirmed);
    }
    return _signInAs(email);
  }

  /// Sign up emails a code (like the server with confirmations on).
  bool confirmations = false;

  /// Accounts waiting for their sign-up code.
  final Set<String> unconfirmed = {};

  /// The code every email carries.
  static const String code = '123456';

  /// Emails sent: `signup EMAIL` / `recovery EMAIL`.
  final List<String> mails = [];

  AuthUser _signInAs(String email) {
    final user = AuthUser(id: idFor(email), email: email);
    _set(user);
    return user;
  }

  @override
  Future<AuthUser?> signUp({
    required String email,
    required String password,
  }) async {
    calls.add('signUp $email');
    await _check();
    if (accounts.containsKey(email)) {
      throw const AuthException(AuthFailure.emailInUse);
    }
    accounts[email] = password;
    if (confirmations) {
      unconfirmed.add(email);
      mails.add('signup $email');
      return null;
    }
    return _signInAs(email);
  }

  @override
  Future<AuthUser> verifySignUp({
    required String email,
    required String code,
  }) async {
    calls.add('verifySignUp $email');
    await _check();
    if (code != FakeAuthRepository.code || !unconfirmed.remove(email)) {
      throw const AuthException(AuthFailure.invalidCode);
    }
    return _signInAs(email);
  }

  @override
  Future<void> resendSignUpCode(String email) async {
    calls.add('resend $email');
    await _check();
    mails.add('signup $email');
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    calls.add('reset $email');
    await _check();
    if (accounts.containsKey(email)) mails.add('recovery $email');
  }

  @override
  Future<AuthUser> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    calls.add('resetPassword $email');
    await _check();
    if (code != FakeAuthRepository.code || !accounts.containsKey(email)) {
      throw const AuthException(AuthFailure.invalidCode);
    }
    if (accounts[email] == newPassword) {
      throw const AuthException(AuthFailure.samePassword);
    }
    accounts[email] = newPassword;
    return _signInAs(email);
  }

  /// Offers "Google ile devam et".
  bool google = false;

  /// The Google account the picker returns.
  String googleEmail = 'google@ornek.com';

  @override
  bool get supportsGoogle => google;

  @override
  Future<AuthUser> signInWithGoogle() async {
    calls.add('google');
    await _check();
    final user = AuthUser(id: idFor(googleEmail), email: googleEmail);
    _set(user);
    return user;
  }

  @override
  Future<void> cancelGoogleSignIn() async {
    calls.add('cancelGoogle');
    final gate = this.gate;
    if (gate != null && !gate.isCompleted) {
      nextFailure = AuthFailure.cancelled;
      gate.complete();
    }
  }

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    _set(null);
  }

  /// Ids of deleted accounts.
  final List<String> deleted = [];

  @override
  Future<void> deleteAccount() async {
    final failure = nextFailure;
    nextFailure = null;
    if (failure != null) throw AuthException(failure, 'fake');
    final user = _user;
    if (user == null) return;
    calls.add('deleteAccount');
    deleted.add(user.id);
    accounts.remove(user.email);
    _set(null);
  }
}

/// In-memory cloud with the server's rules (`supabase/migrations/`):
/// every write gets a server time (one per call, like one transaction), an
/// older `updated_at` never replaces a newer row, timestamps come back in
/// Postgres format (`+00:00`).
class FakeSyncRemote implements SyncRemote {
  /// table → id → row (as the server stores it).
  final Map<String, Map<String, Map<String, Object?>>> tables = {};

  /// user → file name → (bytes, upload time).
  final Map<String, Map<String, (Uint8List, DateTime)>> covers = {};

  DateTime serverTime = DateTime.utc(2026, 12, 3, 12);

  /// The next call throws this failure, then it is cleared.
  SyncFailure? failNext;

  int upsertCalls = 0;

  /// Uploads fail with this once; other calls work.
  SyncFailure? failUpsert;

  /// Only this account's personal rows are served (RLS); `null` = all.
  String? visibleTo;

  final StreamController<void> _live = StreamController<void>.broadcast();

  /// Users and tables currently listening for live changes.
  final List<(String, List<String>)> liveListeners = [];

  /// Another device changed something (live update).
  void announceChange() => _live.add(null);

  @override
  Stream<void> remoteChanges(
    String userId,
    List<String> tables, {
    String? projectId,
  }) {
    final entry = (userId, tables);
    late final StreamSubscription<void> sub;
    late final StreamController<void> out;
    out = StreamController<void>(
      onListen: () {
        liveListeners.add(entry);
        sub = _live.stream.listen(out.add);
      },
      onCancel: () {
        liveListeners.remove(entry);
        return sub.cancel();
      },
    );
    return out.stream;
  }

  static String pgTime(DateTime at) =>
      at.toUtc().toIso8601String().replaceFirst('Z', '+00:00');

  void _maybeFail() {
    final failure = failNext;
    failNext = null;
    if (failure != null) throw SyncException(failure, 'fake');
  }

  DateTime _tick() =>
      serverTime = serverTime.add(const Duration(milliseconds: 1));

  /// Server rows of [table] (copies).
  List<Map<String, Object?>> rows(String table) => [
    for (final r in (tables[table] ?? const {}).values) {...r},
  ];

  @override
  Future<void> upsert(String table, List<Map<String, Object?>> rows) async {
    _maybeFail();
    if (failUpsert case final failure?) {
      failUpsert = null;
      throw SyncException(failure, 'fake');
    }
    upsertCalls++;
    final at = pgTime(_tick());
    final stored = tables.putIfAbsent(table, () => {});
    // RLS: a personal row of another account cannot be overwritten.
    for (final row in rows) {
      final old = stored[row['id']];
      if (old != null &&
          old['project_id'] == null &&
          old['user_id'] != row['user_id']) {
        throw const SyncException(SyncFailure.auth, '42501: row security');
      }
    }
    for (final row in rows) {
      final id = row['id']! as String;
      final old = stored[id];
      if (old != null &&
          DateTime.parse(row['updated_at']! as String)
              .isBefore(DateTime.parse(old['updated_at']! as String))) {
        continue;
      }
      stored[id] = {...row, 'server_updated_at': at};
    }
  }

  /// Puts [row] on the server as another device would (server time [at]).
  void put(String table, Map<String, Object?> row, {DateTime? at}) {
    tables.putIfAbsent(table, () => {})[row['id']! as String] = {
      ...row,
      'server_updated_at': pgTime(at ?? _tick()),
    };
  }

  @override
  Future<List<Map<String, Object?>>> changes(
    String table, {
    required SyncCursor? after,
    required int limit,
    String? projectId,
  }) async {
    _maybeFail();
    DateTime at(Map<String, Object?> r) =>
        DateTime.parse(r['server_updated_at']! as String);
    final all = rows(table)
      ..sort((a, b) {
        final byTime = at(a).compareTo(at(b));
        return byTime != 0
            ? byTime
            : (a['id']! as String).compareTo(b['id']! as String);
      });
    final since = after == null ? null : DateTime.parse(after.at);
    return all
        .where((r) {
          if (r['project_id'] != projectId) return false;
          if (projectId == null &&
              visibleTo != null &&
              r['user_id'] != visibleTo) {
            return false;
          }
          if (after == null) return true;
          final t = at(r);
          if (t.isAfter(since!)) return true;
          return after.id.isNotEmpty &&
              t.isAtSameMomentAs(since) &&
              (r['id']! as String).compareTo(after.id) > 0;
        })
        .take(limit)
        .toList();
  }

  @override
  Future<Set<String>> ownIds(
    String userId,
    String table,
    Set<String> ids,
  ) async {
    _maybeFail();
    return {
      for (final r in rows(table))
        if (r['user_id'] == userId && ids.contains(r['id'])) r['id']! as String,
    };
  }

  /// project → user ids of its participants.
  final Map<String, List<String>> members = {};

  @override
  Future<List<String>> projectMembers(String projectId) async =>
      members[projectId] ?? const [];

  @override
  Future<Map<String, DateTime>> listCovers(String userId) async {
    _maybeFail();
    return {
      for (final e in (covers[userId] ?? const {}).entries) e.key: e.value.$2,
    };
  }

  @override
  Future<void> uploadCover(String userId, String name, Uint8List bytes) async {
    _maybeFail();
    covers.putIfAbsent(userId, () => {})[name] = (bytes, serverTime);
  }

  @override
  Future<Uint8List?> downloadCover(String userId, String name) async {
    _maybeFail();
    return covers[userId]?[name]?.$1;
  }

  @override
  Future<void> deleteCovers(String userId, List<String> names) async {
    _maybeFail();
    final mine = covers[userId] ?? {};
    names.forEach(mine.remove);
  }
}

/// A phone calendar with [events]; [nextAccess] answers the permission
/// request.
class FakeDeviceCalendarSource implements DeviceCalendarSource {
  new({this.current = DeviceCalendarAccess.notAsked});

  DeviceCalendarAccess current;

  /// What the system dialog answers.
  DeviceCalendarAccess nextAccess = DeviceCalendarAccess.granted;

  final List<DeviceEvent> events = [];
  final List<PhoneCalendar> calendarList = [];
  final List<String> opened = [];
  int settingsOpened = 0;

  @override
  bool get isAvailable => true;

  @override
  Future<DeviceCalendarAccess> access() async => current;

  @override
  Future<DeviceCalendarAccess> request() async => current = nextAccess;

  @override
  Future<List<PhoneCalendar>> calendars() async => [...calendarList];

  @override
  Future<List<DeviceEvent>> eventsBetween(DateTime from, DateTime to) async => [
    for (final e in events)
      if (e.start.isBefore(to) && !e.end.isBefore(from)) e,
  ];

  @override
  Future<void> open(String id) async => opened.add(id);

  @override
  Future<void> openSettings() async => settingsOpened++;
}

/// Release feed with a fixed [release] (`null` = nothing readable).
class FakeUpdateSource implements UpdateSource {
  new([this.release]);

  AppRelease? release;
  int calls = 0;

  @override
  Future<AppRelease?> latest() async {
    calls++;
    return release;
  }
}

/// [ReligiousDaysSource] that returns [next] and counts downloads.
class FakeReligiousDaysSource implements ReligiousDaysSource {
  String? next;
  int fetches = 0;

  @override
  Future<String?> fetch() async {
    fetches++;
    return next;
  }
}

/// The phone's address book: [contacts] once [current] is granted.
class FakePhoneContactsSource implements PhoneContactsSource {
  new({this.current = ContactsAccess.notAsked});

  ContactsAccess current;

  /// What the system dialog answers.
  ContactsAccess nextAccess = ContactsAccess.granted;

  final List<ContactBirthday> contacts = [];
  int requests = 0;
  int settingsOpened = 0;

  @override
  bool get isAvailable => true;

  @override
  Future<ContactsAccess> request() async {
    requests++;
    if (current == ContactsAccess.notAsked) current = nextAccess;
    return current;
  }

  @override
  Future<List<ContactBirthday>> birthdays() async {
    if (current != ContactsAccess.granted) throw StateError('no permission');
    return [...contacts];
  }

  @override
  Future<void> openSettings() async => settingsOpened++;
}

/// Shared projects on a pretend server (one user: this device).
class FakeProjectCloud implements ProjectCloud {
  final Map<String, ProjectAccess> projects = {};

  /// code → (project, role it gives)
  final Map<String, (String, ProjectRole)> codes = {};
  final Set<String> joined = {};
  final List<ProjectChange> changes = [];

  void add(
    String id,
    String name,
    String readCode,
    String editCode, {
    ProjectRole? joined,
  }) {
    projects[id] = (id: id, name: name, role: joined ?? ProjectRole.reader);
    codes[readCode] = (id, ProjectRole.reader);
    codes[editCode] = (id, ProjectRole.editor);
    if (joined != null) this.joined.add(id);
  }

  @override
  Future<ProjectAccess> create({
    required String id,
    required String name,
    required String displayName,
    required String readCode,
    required String editCode,
  }) async {
    add(id, name, readCode, editCode, joined: ProjectRole.owner);
    return projects[id]!;
  }

  @override
  Future<ProjectAccess> join({
    required String code,
    required String displayName,
  }) async {
    final match = codes[code.trim().toUpperCase()];
    if (match == null) throw const ProjectException(ProjectFailure.invalidCode);
    final (id, role) = match;
    joined.add(id);
    return projects[id] = (id: id, name: projects[id]!.name, role: role);
  }

  @override
  Future<List<ProjectAccess>> memberships() async => [
    for (final id in joined) projects[id]!,
  ];

  @override
  Future<List<ProjectChange>> activity(String projectId) async => changes;

  @override
  Future<void> setCode({
    required String projectId,
    required ProjectRole role,
    required String code,
  }) async {
    codes
      ..removeWhere((_, v) => v == (projectId, role))
      ..[code] = (projectId, role);
  }
}
