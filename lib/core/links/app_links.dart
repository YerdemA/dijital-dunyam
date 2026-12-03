import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:url_launcher/url_launcher.dart';

part 'app_links.g.dart';

/// Public addresses of the app (also on the website and in the privacy
/// policy).
abstract final class AppLinks {
  static const String contactEmail = 'yusuferdemaykacc@gmail.com';

  static final Uri newIssue = Uri.https(
    'github.com',
    '/YerdemA/dijital-dunyam/issues/new',
  );

  /// A `mailto:` link with a prefilled subject and body. Encoded by hand:
  /// `Uri.queryParameters` writes spaces as `+`, which mail apps show.
  static Uri feedbackMail({required String subject, required String body}) =>
      Uri.parse(
        'mailto:$contactEmail'
        '?subject=${Uri.encodeComponent(subject)}'
        '&body=${Uri.encodeComponent(body)}',
      );
}

/// Opens [url] outside the app; `false` when nothing could open it (e.g. no
/// mail app on Windows).
typedef LinkOpener = Future<bool> Function(Uri url);

/// Opens web pages and mail links (tests record them instead).
@Riverpod(keepAlive: true)
LinkOpener linkOpener(Ref ref) => (url) async {
  try {
    return await launchUrl(url, mode: LaunchMode.externalApplication);
  } on Object {
    return false;
  }
};
