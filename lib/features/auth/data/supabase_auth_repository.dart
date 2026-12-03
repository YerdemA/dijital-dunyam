import 'dart:async';

import 'package:dijital_dunyam/features/auth/domain/auth.dart' as domain;
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// [domain.AuthRepository] on Supabase Auth (email + password).
class SupabaseAuthRepository implements domain.AuthRepository {
  new(this._auth);

  final GoTrueClient _auth;

  static domain.AuthUser? _toUser(User? user) =>
      user == null ? null : domain.AuthUser(id: user.id, email: user.email);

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
  Future<domain.AuthUser> signUp({
    required String email,
    required String password,
  }) => _run(() => _auth.signUp(email: email.trim(), password: password));

  @override
  Future<void> signOut() async {
    try {
      // Default local scope: this device only, works offline too.
      await _auth.signOut();
    } on Object catch (e) {
      debugPrint('Sign out failed: $e');
    }
  }

  Future<domain.AuthUser> _run(Future<AuthResponse> Function() call) async {
    try {
      final response = await call();
      final user = _toUser(response.session?.user ?? response.user);
      if (user == null || response.session == null) {
        // Only with email confirmations on (off until SMTP, Faz 6 / Adım 6).
        throw const domain.AuthException(
          domain.AuthFailure.unknown,
          'no session after auth',
        );
      }
      return user;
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
