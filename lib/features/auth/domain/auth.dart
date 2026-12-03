import 'package:flutter/foundation.dart';

/// The signed-in account.
@immutable
class AuthUser {
  const new({required this.id, this.email});

  /// Server-side user id; stored as `user_id` on every synced row.
  final String id;
  final String? email;

  @override
  bool operator ==(Object other) =>
      other is AuthUser && other.id == id && other.email == email;

  @override
  int get hashCode => Object.hash(id, email);
}

/// Why an account action failed, in terms the user can act on.
enum AuthFailure {
  /// Wrong email or password.
  invalidCredentials,

  /// Sign up with an email that already has an account.
  emailInUse,

  /// The email address is not valid.
  invalidEmail,

  /// Too short or missing letters/digits.
  weakPassword,

  /// Too many attempts; try again later.
  rateLimited,

  /// No connection to the server.
  network,

  /// Anything else (logged).
  unknown,
}

class AuthException implements Exception {
  const new(this.failure, [this.detail]);

  final AuthFailure failure;

  /// Developer-facing reason (logs only).
  final String? detail;

  @override
  String toString() => 'AuthException($failure, $detail)';
}

/// Email + password accounts. Kept provider-neutral so Google / Sign in with
/// Apple can be added as further methods later (iOS needs Apple whenever
/// Google is offered — CLAUDE.md).
abstract interface class AuthRepository {
  /// The current account (emits the current value first), `null` = guest.
  Stream<AuthUser?> watchUser();

  AuthUser? get currentUser;

  /// Throws [AuthException].
  Future<AuthUser> signIn({required String email, required String password});

  /// Creates the account and signs in. Throws [AuthException].
  Future<AuthUser> signUp({required String email, required String password});

  /// Local data stays on the device.
  Future<void> signOut();
}

/// Client-side password rule; mirrors the server (`supabase/config.jsonc`:
/// at least 8 characters with letters and digits).
abstract final class PasswordRule {
  static const int minLength = 8;

  static bool isValid(String password) =>
      password.length >= minLength &&
      password.contains(RegExp('[A-Za-z]')) &&
      password.contains(RegExp('[0-9]'));
}
