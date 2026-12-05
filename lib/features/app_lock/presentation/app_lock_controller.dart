import 'dart:async';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/features/app_lock/data/biometric_auth.dart';
import 'package:dijital_dunyam/features/app_lock/data/recents_privacy.dart';
import 'package:dijital_dunyam/features/app_lock/domain/app_lock.dart';
import 'package:dijital_dunyam/features/settings/data/settings_providers.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'app_lock_controller.g.dart';

/// Outcome of a PIN try on the lock screen.
enum PinResult {
  unlocked,
  wrong,

  /// Too many wrong PINs: no try is accepted until `blockedUntil`.
  blocked,
}

/// The app lock and whether the app is locked now.
@immutable
class AppLockState {
  const new({this.settings = AppLockSettings.off, this.locked = false});

  final AppLockSettings settings;
  final bool locked;

  AppLockState copyWith({AppLockSettings? settings, bool? locked}) =>
      AppLockState(
        settings: settings ?? this.settings,
        locked: locked ?? this.locked,
      );

  /// Time left before another PIN is accepted, or `null`.
  Duration? get waitLeft {
    final until = settings.blockedUntil;
    if (until == null) return null;
    final left = until.difference(clock.now().toUtc());
    return left > Duration.zero ? left : null;
  }

  @override
  bool operator ==(Object other) =>
      other is AppLockState &&
      other.settings == settings &&
      other.locked == locked;

  @override
  int get hashCode => Object.hash(settings, locked);
}

/// Locks the app on start and after it was in the background longer than
/// the chosen time; unlocks with the PIN or biometrics. `main` awaits
/// [load] before the first frame so nothing shows before the lock.
@Riverpod(keepAlive: true)
class AppLockController extends _$AppLockController {
  DateTime? _leftAt;

  @override
  AppLockState build() => const AppLockState();

  AppLockSettings get _settings => state.settings;

  Future<void> load() async {
    try {
      final settings = await ref.read(settingsRepositoryProvider).loadAppLock();
      state = AppLockState(settings: settings, locked: settings.enabled);
    } on Object catch (e) {
      debugPrint('Loading the app lock failed: $e');
    }
  }

  Future<void> _save(AppLockSettings settings) async {
    state = state.copyWith(settings: settings);
    await ref.read(settingsRepositoryProvider).saveAppLock(settings);
  }

  /// The app went to the background (or was minimized).
  void appLeft() {
    if (_settings.enabled && !state.locked) _leftAt = clock.now();
  }

  /// The app is in front again: locks when it was away long enough.
  void appReturned() {
    final left = _leftAt;
    _leftAt = null;
    if (left == null || !_settings.enabled || state.locked) return;
    if (clock.now().difference(left) >= _settings.timeout.duration) {
      state = state.copyWith(locked: true);
    }
  }

  /// Locks now (e.g. a "lock" button).
  void lock() {
    if (_settings.enabled) state = state.copyWith(locked: true);
  }

  /// Whether [pin] is the current PIN (settings changes ask for it).
  bool checkPin(String pin) => PinHasher.verify(pin, _settings.pinHash);

  Future<PinResult> unlockWithPin(String pin) async {
    if (state.waitLeft != null) return PinResult.blocked;
    if (checkPin(pin)) {
      state = state.copyWith(locked: false);
      if (_settings.failures > 0 || _settings.blockedUntil != null) {
        await _save(_settings.copyWith(failures: 0, blockedUntil: null));
      }
      return PinResult.unlocked;
    }
    final failures = _settings.failures + 1;
    final wait = AppLockPolicy.waitAfter(failures);
    await _save(
      _settings.copyWith(
        failures: failures,
        blockedUntil: wait == null ? null : clock.now().toUtc().add(wait),
      ),
    );
    return wait == null ? PinResult.wrong : PinResult.blocked;
  }

  Future<bool> biometricsAvailable() =>
      ref.read(biometricAuthProvider).isAvailable();

  /// Shows the system prompt when biometrics are turned on.
  Future<bool> unlockWithBiometrics(String reason) async {
    if (!_settings.biometrics || !state.locked) return false;
    final ok = await ref.read(biometricAuthProvider).authenticate(reason);
    if (ok) {
      state = state.copyWith(locked: false);
      if (_settings.failures > 0 || _settings.blockedUntil != null) {
        await _save(_settings.copyWith(failures: 0, blockedUntil: null));
      }
    }
    return ok;
  }

  /// Turns the lock on with [pin] (the app stays open now).
  Future<void> enable(String pin, {bool biometrics = false}) => _save(
    _settings.copyWith(
      enabled: true,
      pinHash: PinHasher.hash(pin),
      biometrics: biometrics,
      failures: 0,
      blockedUntil: null,
    ),
  );

  Future<void> disable() async {
    state = state.copyWith(locked: false);
    await _save(AppLockSettings.off.copyWith(timeout: _settings.timeout));
  }

  Future<void> changePin(String pin) =>
      _save(_settings.copyWith(pinHash: PinHasher.hash(pin)));

  Future<void> setBiometrics({required bool on}) =>
      _save(_settings.copyWith(biometrics: on));

  Future<void> setTimeout(AppLockTimeout timeout) =>
      _save(_settings.copyWith(timeout: timeout));
}

/// Keeps the recent apps snapshot hidden for as long as the app lock is on.
/// `main` reads it once; it follows the lock setting from then on.
@Riverpod(keepAlive: true)
void appLockRecentsGuard(Ref ref) {
  final privacy = ref.read(recentsPrivacyProvider);
  ref.listen(appLockControllerProvider, (previous, next) {
    final enabled = next.settings.enabled;
    if (previous?.settings.enabled == enabled) return;
    unawaited(privacy.setHidden(hidden: enabled));
  }, fireImmediately: true);
}
