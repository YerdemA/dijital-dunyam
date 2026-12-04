import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Where a newer religious days list can be downloaded: the bundled file
/// as it is on the repository's main branch. Updating that file gives every
/// app the new years without a new release.
abstract interface class ReligiousDaysSource {
  /// The JSON text, or `null` when offline or not found.
  Future<String?> fetch();
}

class GithubReligiousDaysSource implements ReligiousDaysSource {
  new(this._client);

  static final Uri url = Uri.https(
    'raw.githubusercontent.com',
    '/YerdemA/dijital-dunyam/main/assets/holidays/tr_religious.json',
  );

  static const Duration timeout = Duration(seconds: 10);

  final http.Client _client;

  @override
  Future<String?> fetch() async {
    try {
      final response = await _client
          .get(url, headers: const {'User-Agent': 'Sebbo-holidays'})
          .timeout(timeout);
      if (response.statusCode != 200) {
        debugPrint('Religious days: HTTP ${response.statusCode}');
        return null;
      }
      return response.body;
    } on Object catch (e) {
      debugPrint('Religious days not downloaded: $e');
      return null;
    }
  }
}
