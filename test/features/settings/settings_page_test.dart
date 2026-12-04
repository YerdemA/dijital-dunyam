import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/core/notifications/notification_providers.dart';
import 'package:dijital_dunyam/core/notifications/notification_scheduler.dart';
import 'package:dijital_dunyam/core/notifications/presentation/notification_permission_sheet.dart';
import 'package:dijital_dunyam/features/calendar/presentation/holidays_page.dart';
import 'package:dijital_dunyam/features/settings/domain/settings_repository.dart';
import 'package:dijital_dunyam/features/settings/presentation/settings_page.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  // Tall enough to build the notification section without scrolling.
  const size = Size(400, 1400);

  Future<TestDeps> openSettings(WidgetTester tester, {TestDeps? deps}) async {
    final d = await tester.pumpAppAt(size, deps: deps);
    await tester.tap(find.byTooltip(l10n.settingsTitle));
    await tester.pumpAndSettle();
    return d;
  }

  /// The settings list is built lazily: scroll until the button exists.
  Future<void> showTestButton(WidgetTester tester) => tester.scrollUntilVisible(
    find.byKey(SettingsPage.testButtonKey),
    200,
    scrollable: find.byType(Scrollable).last,
  );

  Future<void> waitForSync(WidgetTester tester) async {
    await tester.pump(
      NotificationSyncController.debounce + const Duration(milliseconds: 50),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows permission state and exact-alarm tile', (tester) async {
    await openSettings(
      tester,
      deps: TestDeps(scheduler: FakeNotificationScheduler(exact: false)),
    );
    expect(
      find.widgetWithText(ListTile, l10n.notificationsGranted),
      findsOneWidget,
    );
    expect(find.text(l10n.exactAlarmDenied), findsOneWidget);
  });

  testWidgets('test button creates a reminder that gets scheduled', (
    tester,
  ) async {
    final deps = await openSettings(tester);
    await showTestButton(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SettingsPage.testButtonKey));
    await tester.pumpAndSettle();
    expect(find.text(l10n.testNotificationScheduled), findsOneWidget);

    final reminders = await deps.reminders.getAll();
    expect(reminders, hasLength(1));
    expect(reminders.single.title, l10n.testNotificationTitle);

    await waitForSync(tester);
    expect(
      deps.scheduler.scheduled.values.single.title,
      l10n.testNotificationTitle,
    );
  });

  testWidgets('asks for permission with an explanation first', (tester) async {
    final deps = await openSettings(
      tester,
      deps: TestDeps(
        scheduler: FakeNotificationScheduler(
          permissionState: NotificationPermission.denied,
        ),
      ),
    );
    expect(
      find.widgetWithText(ListTile, l10n.notificationsDenied),
      findsOneWidget,
    );

    await showTestButton(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SettingsPage.testButtonKey));
    await tester.pumpAndSettle();
    expect(find.byType(NotificationPermissionSheet), findsOneWidget);
    expect(deps.scheduler.permissionRequests, 0);

    await tester.tap(find.text(l10n.grantPermission).last);
    await tester.pumpAndSettle();
    expect(deps.scheduler.permissionRequests, 1);
    expect(
      find.widgetWithText(ListTile, l10n.notificationsGranted),
      findsOneWidget,
    );
  });

  testWidgets('"Şimdi değil" does not trigger the system prompt', (
    tester,
  ) async {
    final deps = await openSettings(
      tester,
      deps: TestDeps(
        scheduler: FakeNotificationScheduler(
          permissionState: NotificationPermission.denied,
        ),
      ),
    );
    await showTestButton(tester);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(SettingsPage.testButtonKey));
    await tester.pumpAndSettle();
    await tester.tap(find.text(l10n.permissionSheetLater));
    await tester.pumpAndSettle();
    expect(deps.scheduler.permissionRequests, 0);
    // The reminder is still saved; it will fire once permission is given.
    expect(await deps.reminders.getAll(), hasLength(1));
  });

  testWidgets('holiday switches are kept on this device', (tester) async {
    final deps = await openSettings(tester);
    await tester.tap(find.byKey(HolidaySwitches.religiousKey));
    await tester.pumpAndSettle();
    expect(deps.settings.flags[SettingsFlag.religiousDaysHidden], isTrue);
    expect(deps.settings.flags[SettingsFlag.officialHolidaysHidden], isNull);
  });
}
