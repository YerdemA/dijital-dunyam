import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dijital_dunyam/features/auth/data/google_sign_in_flow.dart';
import 'package:dijital_dunyam/features/auth/data/oauth_loopback.dart';
import 'package:dijital_dunyam/features/auth/domain/auth.dart' as domain;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _MemoryStorage extends GotrueAsyncStorage {
  final Map<String, String> items = {};

  @override
  Future<String?> getItem({required String key}) async => items[key];

  @override
  Future<void> setItem({required String key, required String value}) async =>
      items[key] = value;

  @override
  Future<void> removeItem({required String key}) async => items.remove(key);
}

/// What the browser does after Google: calls the app's local address.
Future<(int, String)> _browserReturns(Uri url) async {
  final client = HttpClient();
  try {
    final request = await client.getUrl(url);
    final response = await request.close();
    return (response.statusCode, await utf8.decodeStream(response));
  } finally {
    client.close();
  }
}

void main() {
  group('local return address', () {
    test('answers only the callback path and returns its query', () async {
      final loopback = await OAuthLoopback.open();
      addTearDown(loopback.close);
      final redirect = loopback.redirectUri;
      expect(redirect.host, '127.0.0.1');
      expect(OAuthLoopback.ports, contains(redirect.port));

      final params = loopback.waitForCallback(title: 'Tamam <b>', body: 'Dön');
      final (missing, _) = await _browserReturns(
        redirect.replace(path: '/baska'),
      );
      expect(missing, HttpStatus.notFound);
      final (ok, page) = await _browserReturns(
        redirect.replace(queryParameters: {'code': 'abc'}),
      );
      expect(ok, HttpStatus.ok);
      expect(page, contains('Tamam &lt;b&gt;'));
      expect(await params, {'code': 'abc'});
    });

    test('closing it ends the wait', () async {
      final loopback = await OAuthLoopback.open();
      final params = loopback.waitForCallback(title: '', body: '');
      await loopback.close();
      await expectLater(params, throwsA(isA<OAuthLoopbackClosed>()));
    });
  });

  group('browser Google sign-in', () {
    late _MemoryStorage storage;
    late List<http.Request> server;

    GoTrueClient auth() => GoTrueClient(
      url: 'https://proje.supabase.co/auth/v1',
      asyncStorage: storage,
      httpClient: MockClient((request) async {
        server.add(request);
        return http.Response(
          jsonEncode({
            'access_token': 'erisim',
            'token_type': 'bearer',
            'expires_in': 3600,
            'refresh_token': 'yenile',
            'user': {
              'id': 'u1',
              'aud': 'authenticated',
              'email': 'kisi@gmail.com',
              'app_metadata': {'provider': 'google'},
              'user_metadata': <String, Object?>{},
              'created_at': '2026-12-04T00:00:00Z',
            },
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );

    setUp(() {
      storage = _MemoryStorage();
      server = [];
    });

    BrowserGoogleSignInFlow flow(
      FutureOr<bool> Function(Uri url) browser, {
      Duration timeout = const Duration(minutes: 1),
    }) => BrowserGoogleSignInFlow(
      (url) async => await browser(url),
      pageTitle: 'Giriş tamamlandı',
      pageBody: 'Dönebilirsin',
      timeout: timeout,
    );

    Uri redirectOf(Uri googlePage) =>
        Uri.parse(googlePage.queryParameters['redirect_to']!);

    test(
      'opens Google and exchanges the returned code for a session',
      () async {
        late Uri opened;
        final response = await flow((url) {
          opened = url;
          unawaited(
            _browserReturns(
              redirectOf(url).replace(queryParameters: {'code': 'tek-kod'}),
            ),
          );
          return true;
        }).signIn(auth());

        expect(opened.path, '/auth/v1/authorize');
        expect(opened.queryParameters['provider'], 'google');
        expect(opened.queryParameters['prompt'], 'select_account');
        expect(opened.queryParameters['code_challenge'], isNotEmpty);
        expect(redirectOf(opened).path, '/auth/callback');
        expect(response.session?.user.email, 'kisi@gmail.com');
        final exchange = jsonDecode(server.single.body) as Map<String, Object?>;
        expect(exchange['auth_code'], 'tek-kod');
        expect(exchange['code_verifier'], isNotEmpty);
      },
    );

    test('refusing on the Google page is a cancel', () async {
      await expectLater(
        flow((url) {
          unawaited(
            _browserReturns(
              redirectOf(url)
                  .replace(queryParameters: {'error': 'access_denied'}),
            ),
          );
          return true;
        }).signIn(auth()),
        throwsA(
          isA<domain.AuthException>().having(
            (e) => e.failure,
            'failure',
            domain.AuthFailure.cancelled,
          ),
        ),
      );
      expect(server, isEmpty);
    });

    test('cancelling or waiting too long ends quietly', () async {
      final waiting = flow((_) => true);
      final pending = waiting.signIn(auth());
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await waiting.cancel();
      await expectLater(
        pending,
        throwsA(
          isA<domain.AuthException>().having(
            (e) => e.failure,
            'failure',
            domain.AuthFailure.cancelled,
          ),
        ),
      );

      await expectLater(
        flow(
          (_) => true,
          timeout: const Duration(milliseconds: 50),
        ).signIn(auth()),
        throwsA(
          isA<domain.AuthException>().having(
            (e) => e.failure,
            'failure',
            domain.AuthFailure.cancelled,
          ),
        ),
      );
    });

    test('no browser is an error', () async {
      await expectLater(
        flow((_) => false).signIn(auth()),
        throwsA(
          isA<domain.AuthException>().having(
            (e) => e.failure,
            'failure',
            domain.AuthFailure.unknown,
          ),
        ),
      );
    });
  });
}
