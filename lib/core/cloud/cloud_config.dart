/// Supabase connection, passed at build time:
/// `flutter run --dart-define-from-file=env.json` (see `env.example.json`).
///
/// Secrets never live in the code (CLAUDE.md). Without these values the app
/// runs fully offline and the account features stay hidden — tests and CI
/// build without them.
class CloudConfig {
  const new({
    required this.url,
    required this.publishableKey,
    this.googleWebClientId = '',
  });

  /// The values given at build time (empty when missing).
  static const CloudConfig fromEnvironment = CloudConfig(
    url: String.fromEnvironment('SUPABASE_URL'),
    publishableKey: String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
    // ignore: avoid_redundant_argument_values, set at build time
    googleWebClientId: String.fromEnvironment('GOOGLE_WEB_CLIENT_ID'),
  );

  final String url;

  /// Public client key (`sb_publishable_...`); row level security protects
  /// the data, not this key.
  final String publishableKey;

  /// The "Web application" OAuth client of the Google Cloud project (also
  /// set as the Google provider in Supabase). Public; empty = no Google
  /// sign-in in this build.
  final String googleWebClientId;

  bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;

  bool get hasGoogle => isConfigured && googleWebClientId.isNotEmpty;
}
