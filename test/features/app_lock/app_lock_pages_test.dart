import 'package:dijital_dunyam/core/l10n/generated/app_localizations_tr.dart';
import 'package:dijital_dunyam/features/app_lock/domain/app_lock.dart';
import 'package:dijital_dunyam/features/app_lock/presentation/app_lock_section.dart';
import 'package:dijital_dunyam/features/app_lock/presentation/lock_screen.dart';
import 'package:dijital_dunyam/features/app_lock/presentation/pin_dialog.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

void main() {
  final l10n = AppLocalizationsTr();
  const size = Size(400, 1400);

  TestDeps locked({bool biometrics = false, AppLockTimeout? timeout}) {
    final settings = InMemorySettingsRepository()
      ..appLock = AppLockSettings(
        enabled: true,
        pinHash: PinHasher.hash('1234', rounds: 10),
        biometrics: biometrics,
        timeout: timeout ?? AppLockTimeout.oneMinute,
      );
    return TestDeps(settings: settings);
  }

  Future<void> typePin(WidgetTester tester, String pin) async {
    for (final c in pin.split('')) {
      await tester.tap(find.byKey(LockScreen.digitKey(int.parse(c))));
      await tester.pump();
    }
    await tester.tap(find.byKey(LockScreen.unlockKey));
    await tester.pumpAndSettle();
  }

  Future<void> openLockSettings(WidgetTester tester) async {
    await tester.tap(find.byTooltip(l10n.settingsTitle));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.byKey(AppLockSection.toggleKey),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
  }

  Future<void> enterPins(
    WidgetTester tester,
    String pin, [
    String? repeat,
  ]) async {
    await tester.enterText(find.byKey(pinFieldKey), pin);
    if (repeat != null) {
      await tester.enterText(find.byKey(pinRepeatFieldKey), repeat);
    }
    await tester.tap(find.byKey(pinSaveKey));
    await tester.pumpAndSettle();
  }

  testWidgets('no lock by default', (tester) async {
    await tester.pumpAppAt(size);
    expect(find.byType(LockScreen), findsNothing);
  });

  testWidgets('a locked app opens with the right PIN only', (tester) async {
    await tester.pumpAppAt(size, deps: locked());
    expect(find.byType(LockScreen), findsOneWidget);
    expect(find.text(l10n.appLockLockedTitle), findsOneWidget);
    await typePin(tester, '9999');
    expect(find.text(l10n.appLockPinWrong), findsOneWidget);
    expect(find.byType(LockScreen), findsOneWidget);
    await typePin(tester, '1234');
    expect(find.byType(LockScreen), findsNothing);
  });

  testWidgets('a keyboard types the PIN', (tester) async {
    await tester.pumpAppAt(size, deps: locked());
    for (final key in [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit5,
      LogicalKeyboardKey.backspace,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.enter,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.byType(LockScreen), findsNothing);
  });

  testWidgets('fingerprint is offered at once and opens the app', (
    tester,
  ) async {
    final deps = locked(biometrics: true);
    deps.biometrics
      ..available = true
      ..passes = true;
    await tester.pumpAppAt(size, deps: deps);
    await tester.pumpAndSettle();
    expect(deps.biometrics.prompts, 1);
    expect(find.byType(LockScreen), findsNothing);
  });

  testWidgets('five wrong PINs make it wait', (tester) async {
    await tester.pumpAppAt(size, deps: locked());
    for (var i = 0; i < 5; i++) {
      await typePin(tester, '0000');
    }
    expect(find.textContaining('sn sonra'), findsOneWidget);
    final key = tester.widget<TextButton>(find.byKey(LockScreen.digitKey(1)));
    expect(key.onPressed, isNull);
  });

  testWidgets('locks again after the app was away long enough', (tester) async {
    await tester.pumpAppAt(
      size,
      deps: locked(timeout: AppLockTimeout.immediately),
    );
    await typePin(tester, '1234');
    expect(find.byType(LockScreen), findsNothing);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
      await tester.pump();
    }
    await tester.pumpAndSettle();
    expect(find.byType(LockScreen), findsOneWidget);
  });

  testWidgets('settings: turn on with a PIN typed twice, change, turn off', (
    tester,
  ) async {
    final deps = await tester.pumpAppAt(size);
    await openLockSettings(tester);
    await tester.tap(find.byKey(AppLockSection.toggleKey));
    await tester.pumpAndSettle();
    await enterPins(tester, '12', '12');
    expect(find.text(l10n.appLockPinShape), findsOneWidget);
    await enterPins(tester, '2580', '2581');
    expect(find.text(l10n.appLockPinMismatch), findsOneWidget);
    await enterPins(tester, '2580', '2580');
    expect(find.text(l10n.appLockOn), findsOneWidget);
    expect(deps.settings.appLock.enabled, isTrue);
    expect(PinHasher.verify('2580', deps.settings.appLock.pinHash), isTrue);
    expect(find.byType(LockScreen), findsNothing);

    // Timeout.
    await tester.tap(find.byKey(AppLockSection.timeoutKey));
    await tester.pumpAndSettle();
    await tester.tap(
      find.byKey(AppLockSection.timeoutOptionKey(AppLockTimeout.fiveMinutes)),
    );
    await tester.pumpAndSettle();
    expect(deps.settings.appLock.timeout, AppLockTimeout.fiveMinutes);

    // Change: the current PIN first.
    await tester.tap(find.byKey(AppLockSection.changePinKey));
    await tester.pumpAndSettle();
    await enterPins(tester, '1111');
    expect(find.text(l10n.appLockPinWrong), findsOneWidget);
    await enterPins(tester, '2580');
    await enterPins(tester, '3690', '3690');
    expect(PinHasher.verify('3690', deps.settings.appLock.pinHash), isTrue);

    // Off: needs the PIN.
    await tester.tap(find.byKey(AppLockSection.toggleKey));
    await tester.pumpAndSettle();
    await enterPins(tester, '3690');
    expect(deps.settings.appLock.enabled, isFalse);
    expect(find.text(l10n.appLockOff), findsOneWidget);
  });

  testWidgets('biometrics switch shows only when the device has it', (
    tester,
  ) async {
    final deps = locked();
    deps.biometrics.available = true;
    await tester.pumpAppAt(size, deps: deps);
    await typePin(tester, '1234');
    await openLockSettings(tester);
    await tester.scrollUntilVisible(
      find.byKey(AppLockSection.biometricsKey),
      100,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.tap(find.byKey(AppLockSection.biometricsKey));
    await tester.pumpAndSettle();
    expect(deps.settings.appLock.biometrics, isTrue);
  });
}
