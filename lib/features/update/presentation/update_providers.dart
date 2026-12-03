import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:dijital_dunyam/features/update/data/github_update_source.dart';
import 'package:dijital_dunyam/features/update/domain/update.dart';
import 'package:http/http.dart' as http;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:url_launcher/url_launcher.dart';

part 'update_providers.g.dart';

/// Where new versions are looked up; `null` where the store updates the app.
@Riverpod(keepAlive: true)
UpdateSource? updateSource(Ref ref) {
  if (!AppPlatform.supportsUpdateCheck) return null;
  final client = http.Client();
  ref.onDispose(client.close);
  return GithubUpdateSource(client);
}

/// The running app's version (pubspec `version`, without the build number).
@Riverpod(keepAlive: true)
Future<AppVersion?> currentVersion(Ref ref) async =>
    AppVersion.tryParse((await PackageInfo.fromPlatform()).version);

/// A newer release than the running one, or `null`. Checked once per app
/// start.
@Riverpod(keepAlive: true)
Future<AppRelease?> availableUpdate(Ref ref) async {
  final source = ref.watch(updateSourceProvider);
  if (source == null) return null;
  final current = await ref.watch(currentVersionProvider.future);
  if (current == null) return null;
  final latest = await source.latest();
  return latest != null && latest.version > current ? latest : null;
}

typedef LinkOpener = Future<void> Function(Uri url);

/// Opens a web page in the default browser (tests record it instead).
@Riverpod(keepAlive: true)
LinkOpener linkOpener(Ref ref) =>
    (url) => launchUrl(url, mode: LaunchMode.externalApplication);

/// The "new version" snackbar was shown in this run (once per start).
@Riverpod(keepAlive: true)
class UpdateNoticeShown extends _$UpdateNoticeShown {
  @override
  bool build() => false;

  void markShown() => state = true;
}
