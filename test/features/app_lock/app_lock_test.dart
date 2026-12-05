import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/features/app_lock/data/biometric_auth.dart';
import 'package:dijital_dunyam/features/app_lock/data/recents_privacy.dart';
import 'package:dijital_dunyam/features/app_lock/domain/app_lock.dart';
import 'package:dijital_dunyam/features/app_lock/presentation/app_lock_controller.dart';
import 'package:dijital_dunyam/features/settings/data/drift_settings_repository.dart';
import 'package:dijital_dunyam/features/settings/data/settings_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fakes.dart';
import '../../helpers/pump_app.dart';

void main() {
  group('PinHasher', () {
    test('shape: 4 to 8 digits', () {
      expect(PinHasher.isValid('1234'), isTrue);
      expect(PinHasher.isValid('12345678'), isTrue);
      expect(PinHasher.isValid('123'), isFalse);
      expect(PinHasher.isValid('123456789'), isFalse);
      expect(PinHasher.isValid('12a4'), isFalse);
    });

    test('salted hash verifies only the same PIN', () {
      final a = PinHasher.hash('2468');
      final b = PinHasher.hash('2468');
      expect(a, isNot(b), reason: 'random salt');
      expect(a, startsWith('pbkdf2\$${PinHasher.iterations}\$'));
      expect(a, isNot(contains('2468')));
      expect(PinHasher.verify('2468', a), isTrue);
      expect(PinHasher.verify('2469', a), isFalse);
      expect(PinHasher.verify('2468', null), isFalse);
      expect(PinHasher.verify('2468', r'pbkdf2$x$y$z'), isFalse);
      expect(PinHasher.verify('2468', r'pbkdf2$10$!!$??'), isFalse);
    });

    test('known PBKDF2-HMAC-SHA256 test vector', () {
      // PBKDF2-HMAC-SHA256("password", "salt", 1) first 32 bytes.
      final h = PinHasher.hash('password', salt: 'salt'.codeUnits, rounds: 1);
      expect(
        h.split(r'$').last,
        // 120fb6cffcf8b32c43e7225256c4f837a86548c92ccc35480805987cb70be17b
        'Eg+2z/z4syxD5yJSVsT4N6hlSMkszDVICAWYfLcL4Xs=',
      );
    });
  });

  test('waits grow after five wrong PINs', () {
    expect(AppLockPolicy.waitAfter(4), isNull);
    expect(AppLockPolicy.waitAfter(5), const Duration(seconds: 30));
    expect(AppLockPolicy.waitAfter(6), const Duration(minutes: 1));
    expect(AppLockPolicy.waitAfter(50), const Duration(minutes: 16));
  });

  group('controller', () {
    late InMemorySettingsRepository settings;
    late FakeBiometricAuth bio;
    late ProviderContainer container;
    var now = DateTime.utc(2026, 12, 5, 10);

    setUp(() {
      now = DateTime.utc(2026, 12, 5, 10);
      settings = InMemorySettingsRepository()
        ..appLock = AppLockSettings(
          enabled: true,
          pinHash: PinHasher.hash('1234', rounds: 10),
        );
      bio = FakeBiometricAuth();
      container = ProviderContainer(
        overrides: [
          settingsRepositoryProvider.overrideWithValue(settings),
          biometricAuthProvider.overrideWithValue(bio),
        ],
      );
      addTearDown(container.dispose);
    });

    AppLockController lock() =>
        container.read(appLockControllerProvider.notifier);
    AppLockState state() => container.read(appLockControllerProvider);

    Future<T> at<T>(Future<T> Function() body) =>
        withClock(Clock(() => now), body);
    void atNow(void Function() body) => withClock(Clock(() => now), body);

    test('starts locked; the right PIN opens', () async {
      await lock().load();
      expect(state().locked, isTrue);
      expect(await lock().unlockWithPin('0000'), PinResult.wrong);
      expect(settings.appLock.failures, 1);
      expect(await lock().unlockWithPin('1234'), PinResult.unlocked);
      expect(state().locked, isFalse);
      expect(settings.appLock.failures, 0);
    });

    test('blocks after five wrong PINs, until the wait is over', () async {
      await at(() async {
        await lock().load();
        for (var i = 0; i < 4; i++) {
          expect(await lock().unlockWithPin('0000'), PinResult.wrong);
        }
        expect(await lock().unlockWithPin('0000'), PinResult.blocked);
        expect(await lock().unlockWithPin('1234'), PinResult.blocked);
        expect(state().waitLeft, const Duration(seconds: 30));
      });
      now = now.add(const Duration(seconds: 31));
      await at(() async {
        expect(state().waitLeft, isNull);
        expect(await lock().unlockWithPin('1234'), PinResult.unlocked);
        expect(settings.appLock.blockedUntil, isNull);
      });
    });

    test('locks again only after the chosen time away', () async {
      settings.appLock = settings.appLock.copyWith(
        timeout: AppLockTimeout.oneMinute,
      );
      await lock().load();
      await lock().unlockWithPin('1234');
      atNow(() => lock().appLeft());
      now = now.add(const Duration(seconds: 30));
      atNow(() => lock().appReturned());
      expect(state().locked, isFalse);
      atNow(() => lock().appLeft());
      now = now.add(const Duration(minutes: 2));
      atNow(() => lock().appReturned());
      expect(state().locked, isTrue);
    });

    test('biometrics unlock only when turned on', () async {
      await lock().load();
      bio.passes = true;
      expect(await lock().unlockWithBiometrics('r'), isFalse);
      expect(bio.prompts, 0);
      await lock().setBiometrics(on: true);
      expect(await lock().unlockWithBiometrics('r'), isTrue);
      expect(state().locked, isFalse);
    });

    test('enable, change PIN, disable', () async {
      settings.appLock = AppLockSettings.off;
      await lock().load();
      expect(state().locked, isFalse);
      await lock().enable('5555');
      expect(settings.appLock.enabled, isTrue);
      expect(state().locked, isFalse, reason: 'stays open after turning on');
      expect(lock().checkPin('5555'), isTrue);
      await lock().changePin('7777');
      expect(lock().checkPin('5555'), isFalse);
      expect(lock().checkPin('7777'), isTrue);
      await lock().setTimeout(AppLockTimeout.fiveMinutes);
      await lock().disable();
      expect(settings.appLock.enabled, isFalse);
      expect(settings.appLock.pinHash, isNull);
      expect(settings.appLock.timeout, AppLockTimeout.fiveMinutes);
    });
  });

  test('recent apps snapshot is hidden while the lock is on', () async {
    final settings = InMemorySettingsRepository()
      ..appLock = AppLockSettings(
        enabled: true,
        pinHash: PinHasher.hash('1234', rounds: 10),
      );
    final privacy = _FakeRecentsPrivacy();
    final container = ProviderContainer(
      overrides: [
        settingsRepositoryProvider.overrideWithValue(settings),
        biometricAuthProvider.overrideWithValue(FakeBiometricAuth()),
        recentsPrivacyProvider.overrideWithValue(privacy),
      ],
    );
    addTearDown(container.dispose);
    container.read(appLockRecentsGuardProvider);
    expect(privacy.calls, [false], reason: 'not loaded yet: off');
    final lock = container.read(appLockControllerProvider.notifier);
    await lock.load();
    await lock.changePin('5555');
    await lock.disable();
    await lock.enable('6666');
    expect(privacy.calls, [false, true, false, true]);
  });

  test('stored in app settings and read back; damaged value is off', () async {
    final db = inMemoryDatabase();
    addTearDown(db.close);
    final repo = DriftSettingsRepository(db);
    expect(await repo.loadAppLock(), AppLockSettings.off);
    final lock = AppLockSettings(
      enabled: true,
      pinHash: PinHasher.hash('1234', rounds: 10),
      biometrics: true,
      timeout: AppLockTimeout.immediately,
      failures: 3,
      blockedUntil: DateTime.utc(2026, 12, 5, 10, 30),
    );
    await repo.saveAppLock(lock);
    expect(await repo.loadAppLock(), lock);
    await db
        .into(db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            name: DriftSettingsRepository.appLockKey,
            value: '{nope',
          ),
        );
    expect(await repo.loadAppLock(), AppLockSettings.off);
  });
}

class _FakeRecentsPrivacy implements RecentsPrivacy {
  final calls = <bool>[];

  @override
  Future<void> setHidden({required bool hidden}) async => calls.add(hidden);
}
