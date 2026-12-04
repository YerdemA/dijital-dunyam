import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'biometric_auth.g.dart';

/// Fingerprint / face (Android, iOS, macOS) or Windows Hello.
abstract interface class BiometricAuth {
  /// Whether the device can check the user this way right now.
  Future<bool> isAvailable();

  /// Shows the system prompt with [reason]; `true` when the user passed.
  /// Cancelling or any failure gives `false` (the PIN still works).
  Future<bool> authenticate(String reason);
}

/// [BiometricAuth] with the local_auth plugin (Android, Windows, iOS,
/// macOS).
class LocalAuthBiometrics implements BiometricAuth {
  new([LocalAuthentication? auth]) : _auth = auth ?? LocalAuthentication();

  final LocalAuthentication _auth;

  @override
  Future<bool> isAvailable() async {
    try {
      return await _auth.isDeviceSupported() && await _auth.canCheckBiometrics;
    } on Object catch (e) {
      debugPrint('Biometrics check failed: $e');
      return false;
    }
  }

  @override
  Future<bool> authenticate(String reason) async {
    try {
      return await _auth.authenticate(
        localizedReason: reason,
        persistAcrossBackgrounding: true,
      );
    } on Object catch (e) {
      debugPrint('Biometric unlock failed: $e');
      return false;
    }
  }
}

@Riverpod(keepAlive: true)
BiometricAuth biometricAuth(Ref ref) => LocalAuthBiometrics();
