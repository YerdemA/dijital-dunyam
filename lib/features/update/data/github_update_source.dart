import 'dart:async';
import 'dart:convert';

import 'package:dijital_dunyam/features/update/domain/update.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

/// Latest release of the public repository on GitHub Releases (Windows
/// installer, `.github/workflows/release-windows.yml`).
class GithubUpdateSource implements UpdateSource {
  new(this._client, {this.repository = defaultRepository});

  static const String defaultRepository = 'YerdemA/dijital-dunyam';

  static const Duration timeout = Duration(seconds: 10);

  final http.Client _client;
  final String repository;

  @override
  Future<AppRelease?> latest() async {
    try {
      final response = await _client
          .get(
            Uri.https('api.github.com', '/repos/$repository/releases/latest'),
            headers: const {
              'Accept': 'application/vnd.github+json',
              // GitHub requires a User-Agent; no user or device details.
              'User-Agent': 'Sebbo-update-check',
            },
          )
          .timeout(timeout);
      if (response.statusCode != 200) {
        debugPrint('Update check: HTTP ${response.statusCode}');
        return null;
      }
      final json = jsonDecode(response.body);
      if (json is! Map<String, Object?>) return null;
      final version = AppVersion.tryParse('${json['tag_name']}');
      final page = Uri.tryParse('${json['html_url']}');
      if (version == null || page == null || !page.isScheme('https')) {
        return null;
      }
      return AppRelease(version: version, pageUrl: page);
    } on Object catch (e) {
      // Offline or a bad answer: no update notice, nothing else changes.
      debugPrint('Update check failed: $e');
      return null;
    }
  }
}
