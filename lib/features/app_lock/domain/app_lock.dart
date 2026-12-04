import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'app_lock.freezed.dart';

/// How long the app may stay in the background before it locks again.
/// Stored by name: never rename values.
enum AppLockTimeout {
  immediately(Duration.zero),
  oneMinute(Duration(minutes: 1)),
  fiveMinutes(Duration(minutes: 5)),
  fifteenMinutes(Duration(minutes: 15));

  new(this.duration);

  final Duration duration;

  static AppLockTimeout parse(String? name) =>
      values.asNameMap()[name] ?? AppLockTimeout.oneMinute;
}

/// The app lock of this device (never synced or backed up).
@freezed
abstract class AppLockSettings with _$AppLockSettings {
  const factory({
    /// Asks for the PIN (or fingerprint / Windows Hello) on opening.
    @Default(false) bool enabled,

    /// The PIN as [PinHasher.hash] stored it; set whenever [enabled].
    String? pinHash,

    /// Fingerprint / face / Windows Hello may unlock instead of the PIN.
    @Default(false) bool biometrics,
    @Default(AppLockTimeout.oneMinute) AppLockTimeout timeout,

    /// Wrong PINs in a row (kept across restarts).
    @Default(0) int failures,

    /// No PIN is accepted before this moment (UTC) after many wrong ones.
    DateTime? blockedUntil,
  }) = _AppLockSettings;

  static const AppLockSettings off = AppLockSettings();
}

/// Waiting after wrong PINs: free tries, then 30 s doubling up to 16 min.
abstract final class AppLockPolicy {
  static const int freeTries = 5;
  static const Duration firstWait = Duration(seconds: 30);
  static const int maxDoublings = 5;

  /// Wait after the [failures]-th wrong PIN in a row, or `null`.
  static Duration? waitAfter(int failures) {
    if (failures < freeTries) return null;
    final doublings = math.min(failures - freeTries, maxDoublings);
    return firstWait * (1 << doublings);
  }
}

/// PINs are kept only as a salted PBKDF2-HMAC-SHA256 hash:
/// `pbkdf2$<iterations>$<salt base64>$<hash base64>`.
abstract final class PinHasher {
  static const int minLength = 4;
  static const int maxLength = 8;
  static const int iterations = 20000;
  static const int saltLength = 16;

  /// Whether [pin] has the right shape: 4–8 digits.
  static bool isValid(String pin) =>
      pin.length >= minLength &&
      pin.length <= maxLength &&
      RegExp(r'^\d+$').hasMatch(pin);

  static String hash(String pin, {List<int>? salt, int rounds = iterations}) {
    final s = salt ?? _randomSalt();
    final key = _pbkdf2(utf8.encode(pin), s, rounds);
    return 'pbkdf2\$$rounds\$${base64Encode(s)}\$${base64Encode(key)}';
  }

  /// Whether [pin] matches [stored]; `false` for a damaged [stored].
  static bool verify(String pin, String? stored) {
    final parts = stored?.split(r'$');
    if (parts == null || parts.length != 4 || parts[0] != 'pbkdf2') {
      return false;
    }
    final rounds = int.tryParse(parts[1]);
    if (rounds == null || rounds < 1) return false;
    try {
      final salt = base64Decode(parts[2]);
      final expected = base64Decode(parts[3]);
      final actual = _pbkdf2(utf8.encode(pin), salt, rounds);
      // Constant-time comparison.
      if (actual.length != expected.length) return false;
      var diff = 0;
      for (var i = 0; i < actual.length; i++) {
        diff |= actual[i] ^ expected[i];
      }
      return diff == 0;
    } on FormatException {
      return false;
    }
  }

  static List<int> _randomSalt() {
    final random = math.Random.secure();
    return [for (var i = 0; i < saltLength; i++) random.nextInt(256)];
  }

  /// One block of PBKDF2 (32 bytes: SHA-256's size is all we need).
  static Uint8List _pbkdf2(List<int> password, List<int> salt, int rounds) {
    final hmac = Hmac(sha256, password);
    var u = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
    final out = Uint8List.fromList(u);
    for (var i = 1; i < rounds; i++) {
      u = hmac.convert(u).bytes;
      for (var j = 0; j < out.length; j++) {
        out[j] ^= u[j];
      }
    }
    return out;
  }
}
