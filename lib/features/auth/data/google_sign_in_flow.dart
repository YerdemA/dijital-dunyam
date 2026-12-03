import 'dart:async';

import 'package:dijital_dunyam/features/auth/data/oauth_loopback.dart';
import 'package:dijital_dunyam/features/auth/domain/auth.dart' as domain;
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// How this platform gets a Google session for Supabase.
abstract interface class GoogleSignInFlow {
  /// Signs in on [auth]. Throws [domain.AuthException] (cancelled when the
  /// user backs out) or Supabase's own errors.
  Future<AuthResponse> signIn(GoTrueClient auth);

  /// Stops a sign-in that is waiting for the user.
  Future<void> cancel();

  /// Forgets the chosen Google account (the picker shows again next time).
  Future<void> signOut();
}

/// Android: the system account picker returns an ID token that Supabase
/// verifies (no browser).
class NativeGoogleSignInFlow implements GoogleSignInFlow {
  new(this.serverClientId);

  /// The web OAuth client id: the ID token is issued for it, and Supabase's
  /// Google provider accepts it.
  final String serverClientId;

  Future<void>? _initialized;

  GoogleSignIn get _google => GoogleSignIn.instance;

  Future<void> _init() =>
      _initialized ??= _google.initialize(serverClientId: serverClientId);

  @override
  Future<AuthResponse> signIn(GoTrueClient auth) async {
    final String? idToken;
    try {
      await _init();
      final account = await _google.authenticate();
      idToken = account.authentication.idToken;
    } on GoogleSignInException catch (e) {
      throw domain.AuthException(switch (e.code) {
        GoogleSignInExceptionCode.canceled ||
        GoogleSignInExceptionCode.interrupted => domain.AuthFailure.cancelled,
        _ => domain.AuthFailure.unknown,
      }, '${e.code}: ${e.description}');
    }
    if (idToken == null) {
      throw const domain.AuthException(
        domain.AuthFailure.unknown,
        'Google returned no ID token',
      );
    }
    return await auth.signInWithIdToken(
      provider: OAuthProvider.google,
      idToken: idToken,
    );
  }

  @override
  Future<void> cancel() async {}

  @override
  Future<void> signOut() async {
    try {
      await _init();
      await _google.signOut();
    } on Object {
      // Nothing to forget.
    }
  }
}

/// Desktop: Google's page opens in the browser and returns to a local
/// address of this app with a one-time code (PKCE), exchanged for the
/// session. The address must be allowed in Supabase (`auth.
/// additional_redirect_urls`, `OAuthLoopback.ports`).
class BrowserGoogleSignInFlow implements GoogleSignInFlow {
  new(
    this._open, {
    required this.pageTitle,
    required this.pageBody,
    this.timeout = const Duration(minutes: 5),
  });

  final Future<bool> Function(Uri url) _open;

  /// Shown in the browser tab once the app has the code.
  final String pageTitle;
  final String pageBody;

  final Duration timeout;

  OAuthLoopback? _pending;

  static const domain.AuthException _cancelled = domain.AuthException(
    domain.AuthFailure.cancelled,
  );

  @override
  Future<AuthResponse> signIn(GoTrueClient auth) async {
    await cancel();
    final loopback = _pending = await OAuthLoopback.open();
    try {
      final oauth = await auth.getOAuthSignInUrl(
        provider: OAuthProvider.google,
        redirectTo: '${loopback.redirectUri}',
        queryParams: const {'prompt': 'select_account'},
      );
      if (!await _open(Uri.parse(oauth.url))) {
        throw const domain.AuthException(
          domain.AuthFailure.unknown,
          'browser did not open',
        );
      }
      final Map<String, String> params;
      try {
        params = await loopback
            .waitForCallback(title: pageTitle, body: pageBody)
            .timeout(timeout);
      } on TimeoutException {
        throw _cancelled;
      } on OAuthLoopbackClosed {
        // cancel() closed the address.
        throw _cancelled;
      }
      final code = params['code'];
      if (code == null) {
        throw domain.AuthException(
          params['error'] == 'access_denied'
              ? domain.AuthFailure.cancelled
              : domain.AuthFailure.unknown,
          '${params['error']}: ${params['error_description']}',
        );
      }
      final session = await auth.exchangeCodeForSession(code);
      return AuthResponse(session: session.session);
    } finally {
      await loopback.close();
      if (identical(_pending, loopback)) _pending = null;
    }
  }

  @override
  Future<void> cancel() async {
    final pending = _pending;
    _pending = null;
    await pending?.close();
  }

  @override
  Future<void> signOut() async {}
}
