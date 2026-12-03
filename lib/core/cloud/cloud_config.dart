/// Supabase connection, passed at build time:
/// `flutter run --dart-define-from-file=env.json` (see `env.example.json`).
///
/// Secrets never live in the code (CLAUDE.md). Without these values the app
/// runs fully offline and the account features stay hidden — tests and CI
/// build without them.
class CloudConfig {
  const new({required this.url, required this.publishableKey});

  /// The values given at build time (empty when missing).
  static const CloudConfig fromEnvironment = CloudConfig(
    url: String.fromEnvironment('SUPABASE_URL'),
    publishableKey: String.fromEnvironment('SUPABASE_PUBLISHABLE_KEY'),
  );

  final String url;

  /// Public client key (`sb_publishable_...`); row level security protects
  /// the data, not this key.
  final String publishableKey;

  bool get isConfigured => url.isNotEmpty && publishableKey.isNotEmpty;
}
