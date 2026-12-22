import 'dart:async';

import 'package:dijital_dunyam/features/auth/data/google_sign_in_flow.dart';
import 'package:dijital_dunyam/features/auth/domain/auth.dart' as domain;
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// [domain.AuthRepository] on Supabase Auth (email + password, Google).
class SupabaseAuthRepository implements domain.AuthRepository {
  new(this._client, {this._google});

  final SupabaseClient _client;

  /// `null` = no Google sign-in in this build / on this platform.
  final GoogleSignInFlow? _google;

  GoTrueClient get _auth => _client.auth;

  /// Private bucket of list covers, one folder per user.
  static const String coverBucket = 'covers';

  static domain.AuthUser? _toUser(User? user) =>
      user == null || user.isAnonymous
      ? null
      : domain.AuthUser(id: user.id, email: user.email);

  @override
  domain.AuthUser? get currentUser => _toUser(_auth.currentUser);

  @override
  Stream<domain.AuthUser?> watchUser() async* {
    yield currentUser;
    yield* _auth.onAuthStateChange
        .map((state) => _toUser(state.session?.user))
        .distinct();
  }

  @override
  Future<domain.AuthUser> signIn({
    required String email,
    required String password,
  }) => _run(
    () => _auth.signInWithPassword(email: email.trim(), password: password),
  );

  @override
  Future<domain.AuthUser?> signUp({
    required String email,
    required String password,
  }) => _guard(() async {
    final response = await _auth.signUp(
      email: email.trim(),
      password: password,
    );
    final user = response.user;
    // With confirmations on, an address that already has an account gets
    // an obfuscated user without identities (and no email).
    if (user != null && (user.identities?.isEmpty ?? false)) {
      throw const domain.AuthException(domain.AuthFailure.emailInUse);
    }
    return response.session == null ? null : _toUser(response.session!.user);
  });

  @override
  Future<domain.AuthUser> verifySignUp({
    required String email,
    required String code,
  }) => _run(
    () => _auth.verifyOTP(
      type: OtpType.signup,
      email: email.trim(),
      token: code.trim(),
    ),
  );

  @override
  Future<void> resendSignUpCode(String email) =>
      _guard(() => _auth.resend(type: OtpType.signup, email: email.trim()));

  @override
  Future<void> sendPasswordReset(String email) =>
      _guard(() => _auth.resetPasswordForEmail(email.trim()));

  @override
  Future<domain.AuthUser> resetPassword({
    required String email,
    required String code,
    required String newPassword,
  }) => _guard(() async {
    // A retry after a refused password: the code was already used and the
    // recovery session is open.
    if (_auth.currentUser?.email != email.trim()) {
      await _run(
        () => _auth.verifyOTP(
          type: OtpType.recovery,
          email: email.trim(),
          token: code.trim(),
        ),
      );
    }
    final response = await _auth.updateUser(
      UserAttributes(password: newPassword),
    );
    return _toUser(response.user)!;
  });

  @override
  bool get supportsGoogle => _google != null;

  @override
  Future<domain.AuthUser> signInWithGoogle() {
    final google = _google;
    if (google == null) {
      throw const domain.AuthException(
        domain.AuthFailure.unknown,
        'Google sign-in is not set up',
      );
    }
    return _run(() => google.signIn(_auth));
  }

  @override
  Future<void> cancelGoogleSignIn() async {
    await _google?.cancel();
  }

  @override
  Future<void> signOut() async {
    await _google?.signOut();
    try {
      // Default local scope: this device only, works offline too.
      await _auth.signOut();
    } on Object catch (e) {
      debugPrint('Sign out failed: $e');
    }
  }

  @override
  Future<void> deleteAccount() async {
    final user = _auth.currentUser;
    if (user == null) return;
    try {
      // Storage first: SQL cannot delete files (supabase/migrations/
      // *_delete_account.sql).
      final covers = _client.storage.from(coverBucket);
      while (true) {
        final files = await covers.list(
          path: user.id,
          searchOptions: const SearchOptions(limit: 1000),
        );
        final names = [
          for (final f in files)
            if (f.id != null) '${user.id}/${f.name}',
        ];
        if (names.isEmpty) break;
        await covers.remove(names);
      }
      await _client.rpc<void>('delete_account');
    } on StorageException catch (e) {
      throw domain.AuthException(
        domain.AuthFailure.unknown,
        '${e.statusCode}: ${e.message}',
      );
    } on PostgrestException catch (e) {
      throw domain.AuthException(
        domain.AuthFailure.unknown,
        '${e.code}: ${e.message}',
      );
    } on AuthException catch (e) {
      throw domain.AuthException(mapFailure(e), '${e.code}: ${e.message}');
    } on Exception catch (e) {
      throw domain.AuthException(domain.AuthFailure.network, '$e');
    }
    // The session belongs to a deleted user now.
    await signOut();
  }

  /// Runs an auth call that must end with a session.
  Future<domain.AuthUser> _run(Future<AuthResponse> Function() call) =>
      _guard(() async {
        final response = await call();
        final user = _toUser(response.session?.user ?? response.user);
        if (user == null || response.session == null) {
          throw const domain.AuthException(
            domain.AuthFailure.unknown,
            'no session after auth',
          );
        }
        return user;
      });

  /// Maps errors to [domain.AuthException].
  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on domain.AuthException {
      rethrow;
    } on AuthException catch (e) {
      throw domain.AuthException(mapFailure(e), '${e.code}: ${e.message}');
    } on Exception catch (e) {
      // HTTP client / socket errors arrive unwrapped when offline.
      throw domain.AuthException(domain.AuthFailure.network, '$e');
    }
  }

  /// Supabase error → what the user can do about it.
  @visibleForTesting
  static domain.AuthFailure mapFailure(AuthException e) {
    if (e is AuthRetryableFetchException) return domain.AuthFailure.network;
    if (e is AuthWeakPasswordException) return domain.AuthFailure.weakPassword;
    return switch (e.code) {
      'invalid_credentials' => domain.AuthFailure.invalidCredentials,
      'otp_expired' || 'otp_disabled' => domain.AuthFailure.invalidCode,
      'email_not_confirmed' => domain.AuthFailure.emailNotConfirmed,
      'same_password' => domain.AuthFailure.samePassword,
      'user_already_exists' || 'email_exists' => domain.AuthFailure.emailInUse,
      'email_address_invalid' ||
      'validation_failed' => domain.AuthFailure.invalidEmail,
      'weak_password' => domain.AuthFailure.weakPassword,
      'over_request_rate_limit' ||
      'over_email_send_rate_limit' => domain.AuthFailure.rateLimited,
      _ =>
        e.statusCode == '429'
            ? domain.AuthFailure.rateLimited
            : domain.AuthFailure.unknown,
    };
  }
}
