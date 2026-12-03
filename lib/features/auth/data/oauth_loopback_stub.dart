/// The sign-in address was closed before the browser came back.
class OAuthLoopbackClosed implements Exception {
  const new();
}

/// No local server on this platform.
class OAuthLoopback {
  new _();

  static const List<int> ports = [53182, 53183, 53184];

  static Future<OAuthLoopback> open() =>
      throw UnsupportedError('No browser sign-in on this platform');

  Uri get redirectUri => throw UnsupportedError('No local server');

  Future<Map<String, String>> waitForCallback({
    required String title,
    required String body,
  }) => throw UnsupportedError('No local server');

  Future<void> close() async {}
}
