import 'dart:convert';
import 'dart:io';

import 'package:dijital_dunyam/core/l10n/app_language.dart';

/// A one-shot local address (`http://127.0.0.1:<port>/auth/callback`) that
/// receives the browser after Google sign-in. Listens on the loopback
/// interface only, so other devices cannot reach it.
/// The sign-in address was closed before the browser came back.
class OAuthLoopbackClosed implements Exception {
  const new();
}

class OAuthLoopback {
  new _(this._server);

  final HttpServer _server;

  /// Fixed so they can be allowed in Supabase; the first free one is used.
  static const List<int> ports = [53182, 53183, 53184];

  static const String path = '/auth/callback';

  static Future<OAuthLoopback> open() async {
    SocketException? last;
    for (final port in ports) {
      try {
        return OAuthLoopback._(
          await HttpServer.bind(InternetAddress.loopbackIPv4, port),
        );
      } on SocketException catch (e) {
        last = e;
      }
    }
    throw last ?? const SocketException('No free port');
  }

  Uri get redirectUri => Uri(
    scheme: 'http',
    host: InternetAddress.loopbackIPv4.address,
    port: _server.port,
    path: path,
  );

  /// The callback's query (`code`, or `error`). Answers the browser with a
  /// small page ([title], [body]). Throws [OAuthLoopbackClosed] when
  /// [close]d first.
  Future<Map<String, String>> waitForCallback({
    required String title,
    required String body,
  }) async {
    await for (final request in _server) {
      if (request.method != 'GET' || request.uri.path != path) {
        request.response.statusCode = HttpStatus.notFound;
        await request.response.close();
        continue;
      }
      const esc = HtmlEscape();
      final t = esc.convert(title);
      final b = esc.convert(body);
      request.response
        ..statusCode = HttpStatus.ok
        ..headers.contentType = ContentType.html
        ..headers.set('Cache-Control', 'no-store')
        ..write('''
<!DOCTYPE html>
<html lang="${AppLocales.current.languageCode}">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width">
<title>$t</title>
<style>
body { font-family: system-ui, sans-serif; display: grid;
  place-items: center; min-height: 90vh; margin: 0; }
main { text-align: center; max-width: 28rem; padding: 2rem; }
h1 { font-size: 1.4rem; }
</style>
</head>
<body><main><h1>$t</h1><p>$b</p></main></body>
</html>
''');
      await request.response.close();
      return request.uri.queryParameters;
    }
    throw const OAuthLoopbackClosed();
  }

  Future<void> close() => _server.close(force: true);
}
