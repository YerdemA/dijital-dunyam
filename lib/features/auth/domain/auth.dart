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

  /// The emailed code is wrong or expired.
  invalidCode,

  /// Sign in before the sign-up code was entered.
  emailNotConfirmed,

  /// A new password equal to the old one.
  samePassword,

  /// No connection to the server.
  /// The user closed the Google window or the browser sign-in timed out
  /// (nothing to show).
  cancelled,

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

/// Email + password and Google accounts. Kept provider-neutral so Sign in
/// with Apple can be added later (iOS needs Apple whenever Google is offered
/// — CLAUDE.md).
abstract interface class AuthRepository {
  /// The current account (emits the current value first), `null` = guest.
  Stream<AuthUser?> watchUser();

  AuthUser? get currentUser;

  /// Throws [AuthException].
  Future<AuthUser> signIn({required String email, required String password});

  /// Creates the account. Returns the signed-in user, or `null` when a
  /// confirmation code was emailed (finish with [verifySignUp]). Throws
  /// [AuthException].
  Future<AuthUser?> signUp({required String email, required String password});

  /// Confirms a new account with the emailed code and signs in. Throws
  /// [AuthException].
  Future<AuthUser> verifySignUp({required String email, required String code});

  /// Emails a new sign-up code. Throws [AuthException].
  Future<void> resendSignUpCode(String email);

  /// Emails a password reset code (silently nothing for an unknown address).
  /// Throws [AuthException].
  Future<void> sendPasswordReset(String email);

  /// Sets a new password with the emailed reset code and signs in. Throws
  /// [AuthException].
  Future<AuthUser> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  });

  /// Whether "Google ile devam et" is offered (configured and supported on
  /// this platform).
  bool get supportsGoogle;

  /// Signs in (or creates the account) with Google: the phone's account
  /// picker on Android, the browser on desktop. An address that already has
  /// an e-mail account joins it. Throws [AuthException]
  /// ([AuthFailure.cancelled] when the user backs out).
  Future<AuthUser> signInWithGoogle();

  /// Stops a browser sign-in that is waiting (desktop).
  Future<void> cancelGoogleSignIn();

  /// Local data stays on the device.
  Future<void> signOut();

  /// Deletes the account and everything stored with it in the cloud (rows
  /// and cover images), then signs out. Device data is not touched. Throws
  /// [AuthException].
  Future<void> deleteAccount();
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
