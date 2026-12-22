import 'dart:io';

import 'package:dijital_dunyam/app.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/core/l10n/app_language.dart';
import 'package:dijital_dunyam/core/links/app_links.dart';
import 'package:dijital_dunyam/core/notifications/notification_providers.dart';
import 'package:dijital_dunyam/core/platform/app_tray.dart';
import 'package:dijital_dunyam/core/sharing/document_printer.dart';
import 'package:dijital_dunyam/core/sharing/file_exporter.dart';
import 'package:dijital_dunyam/core/sharing/file_importer.dart';
import 'package:dijital_dunyam/features/app_lock/data/biometric_auth.dart';
import 'package:dijital_dunyam/features/app_lock/presentation/app_lock_controller.dart';
import 'package:dijital_dunyam/features/auth/data/auth_providers.dart';
import 'package:dijital_dunyam/features/birthdays/data/birthdays_providers.dart';
import 'package:dijital_dunyam/features/birthdays/data/plugin_phone_contacts_source.dart';
import 'package:dijital_dunyam/features/calendar/data/plugin_device_calendar_source.dart';
import 'package:dijital_dunyam/features/calendar/presentation/device_calendar_providers.dart';
import 'package:dijital_dunyam/features/calendar/presentation/holiday_providers.dart';
import 'package:dijital_dunyam/features/home_widgets/data/home_widget_bridge.dart';
import 'package:dijital_dunyam/features/lists/data/lists_providers.dart';
import 'package:dijital_dunyam/features/onboarding/presentation/onboarding_controller.dart';
import 'package:dijital_dunyam/features/projects/data/projects_providers.dart';
import 'package:dijital_dunyam/features/settings/data/settings_providers.dart';
import 'package:dijital_dunyam/features/settings/presentation/appearance_controller.dart';
import 'package:dijital_dunyam/features/settings/presentation/language_controller.dart';
import 'package:dijital_dunyam/features/sync/data/sync_providers.dart';
import 'package:dijital_dunyam/features/update/domain/update.dart';
import 'package:dijital_dunyam/features/update/presentation/update_providers.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

/// Test doubles used by [PumpApp.pumpAppAt]; read them back in assertions.
class TestDeps {
  new({
    FakeNotificationScheduler? scheduler,
    InMemoryReminderRepository? reminders,
    InMemorySettingsRepository? settings,
    AppDatabase? db,
    FakeCoverStore? covers,
    FakeFileExporter? exporter,
    FakeFileImporter? importer,
    this.auth,
    this.remote,
    this.projects,
    this.phoneCalendar,
    this.phoneContacts,
    this.updates,
    AppVersion? version,
    String? religiousDays,
  }) : religiousDays = religiousDays ?? bundledReligiousDaysJson,
       version = version ?? const AppVersion(0, 1, 0),
       exporter = exporter ?? FakeFileExporter(),
       importer = importer ?? FakeFileImporter(),
       db = db ?? inMemoryDatabase(),
       covers = covers ?? FakeCoverStore(),
       scheduler = scheduler ?? FakeNotificationScheduler(),
       reminders = reminders ?? InMemoryReminderRepository(),
       settings = settings ?? InMemorySettingsRepository();

  final FakeNotificationScheduler scheduler;
  final InMemoryReminderRepository reminders;
  final InMemorySettingsRepository settings;

  /// In-memory SQLite for the feature repositories (notes, lists).
  final AppDatabase db;

  final FakeCoverStore covers;

  /// Records exported files instead of sharing / saving them.
  final FakeFileExporter exporter;

  /// Returns a prepared file instead of opening a picker.
  final FakeFileImporter importer;

  /// Records printed PDFs instead of opening the print dialog.
  final FakeDocumentPrinter printer = FakeDocumentPrinter();

  /// Fingerprint / Windows Hello: unavailable unless set.
  final FakeBiometricAuth biometrics = FakeBiometricAuth();

  /// Language of the test device (the app follows it by default).
  Locale deviceLocale = const Locale('tr');

  /// Windows notification area: off unless `supportedHere` is set.
  final FakeAppTray tray = FakeAppTray();

  /// Home screen widgets: records what the app publishes.
  final FakeHomeWidgets homeWidgets = FakeHomeWidgets();

  /// Accounts; `null` = a build without cloud (account UI hidden).
  final FakeAuthRepository? auth;

  /// The cloud for sync; `null` = no sync.
  final FakeSyncRemote? remote;

  /// Shared projects; `null` = no cloud.
  final FakeProjectCloud? projects;

  /// The phone's calendar; `null` = none (like Windows).
  final FakeDeviceCalendarSource? phoneCalendar;

  /// The phone's address book; `null` = none (like Windows).
  final FakePhoneContactsSource? phoneContacts;

  /// New-version feed; `null` = no update check (like phones).
  final FakeUpdateSource? updates;

  /// The running app's version.
  final AppVersion version;

  /// Web pages the app opened.
  final List<Uri> openedLinks = [];

  /// Whether opening a link succeeds (`false` = no app for it).
  bool linksOpen = true;

  /// The bundled religious days list (default: the real asset).
  final String religiousDays;

  /// Downloads of a newer list (none expected while the asset is current).
  final FakeReligiousDaysSource religiousDaysSource = FakeReligiousDaysSource();
}

/// `assets/holidays/tr_religious.json`, read once.
final String bundledReligiousDaysJson = File(religiousDaysAsset)
    .readAsStringSync();

/// Fresh in-memory database; streams close synchronously so widget tests
/// do not leave timers behind.
AppDatabase inMemoryDatabase() => AppDatabase(
  DatabaseConnection(NativeDatabase.memory(), closeStreamsSynchronously: true),
);

extension PumpApp on WidgetTester {
  /// Pumps the whole app at a logical window [size] with fake platform
  /// services (no SQLite, no OS notifications).
  Future<TestDeps> pumpAppAt(Size size, {TestDeps? deps}) async {
    final d = deps ?? TestDeps();
    view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(view.reset);
    // A Turkish device unless a test says otherwise ("system" language).
    platformDispatcher
      ..localeTestValue = d.deviceLocale
      ..localesTestValue = [d.deviceLocale];
    addTearDown(platformDispatcher.clearAllTestValues);
    addTearDown(() => AppLocales.current = AppLocales.fallback);
    addTearDown(d.db.close);
    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(d.db),
        coverStoreProvider.overrideWithValue(d.covers),
        reminderRepositoryProvider.overrideWithValue(d.reminders),
        notificationSchedulerProvider.overrideWithValue(d.scheduler),
        settingsRepositoryProvider.overrideWithValue(d.settings),
        fileExporterProvider.overrideWithValue(d.exporter),
        documentPrinterProvider.overrideWithValue(d.printer),
        biometricAuthProvider.overrideWithValue(d.biometrics),
        appTrayProvider.overrideWithValue(d.tray),
        homeWidgetBridgeProvider.overrideWithValue(d.homeWidgets),
        fileImporterProvider.overrideWithValue(d.importer),
        authRepositoryProvider.overrideWithValue(d.auth),
        syncRemoteProvider.overrideWithValue(d.remote),
        projectCloudProvider.overrideWithValue(d.projects),
        projectUserIdProvider.overrideWith(
          (ref) => Stream.value(d.projects == null ? null : 'project-user'),
        ),
        deviceCalendarSourceProvider.overrideWithValue(
          d.phoneCalendar ?? const NoDeviceCalendarSource(),
        ),
        phoneContactsSourceProvider.overrideWithValue(
          d.phoneContacts ?? const NoPhoneContactsSource(),
        ),
        updateSourceProvider.overrideWithValue(d.updates),
        bundledReligiousDaysProvider.overrideWith(
          (ref) async => d.religiousDays,
        ),
        religiousDaysSourceProvider.overrideWithValue(d.religiousDaysSource),
        currentVersionProvider.overrideWith((ref) async => d.version),
        linkOpenerProvider.overrideWithValue((url) async {
          d.openedLinks.add(url);
          return d.linksOpen;
        }),
      ],
    );
    // Same startup order as main(): stored appearance first.
    await container.read(appearanceControllerProvider.notifier).load();
    await container.read(languageControllerProvider.notifier).load();
    await container.read(appLockControllerProvider.notifier).load();
    // May query the database: real async work.
    await runAsync(
      () => container.read(onboardingControllerProvider.notifier).load(),
    );
    // Same as main(): a signed-in account owns this device's data.
    container
      ..read(accountDataClaimerProvider)
      ..read(syncControllerProvider);
    await pumpWidget(
      _DisposeOnUnmount(
        container: container,
        child: UncontrolledProviderScope(
          container: container,
          child: const DijitalDunyamApp(),
        ),
      ),
    );
    await pumpAndSettle();
    return d;
  }

  /// Resizes the test window and settles.
  Future<void> resizeTo(Size size) async {
    view.physicalSize = size;
    await pumpAndSettle();
  }
}

/// Disposes [container] when the test tree is torn down — like
/// `ProviderScope` does — so provider timers do not outlive the test.
class _DisposeOnUnmount extends StatefulWidget {
  const new({required this.container, required this.child});

  final ProviderContainer container;
  final Widget child;

  @override
  State<_DisposeOnUnmount> createState() => _DisposeOnUnmountState();
}

class _DisposeOnUnmountState extends State<_DisposeOnUnmount> {
  @override
  void dispose() {
    widget.container.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
