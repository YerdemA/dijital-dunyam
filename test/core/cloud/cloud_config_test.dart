import 'package:dijital_dunyam/core/cloud/cloud_config.dart';
import 'package:dijital_dunyam/core/cloud/cloud_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('needs both the URL and the key', () {
    expect(
      const CloudConfig(
        url: 'https://x.supabase.co',
        publishableKey: 'k',
      ).isConfigured,
      isTrue,
    );
    expect(
      const CloudConfig(url: '', publishableKey: 'k').isConfigured,
      isFalse,
    );
    expect(
      const CloudConfig(
        url: 'https://x.supabase.co',
        publishableKey: '',
      ).isConfigured,
      isFalse,
    );
  });

  test('tests and CI build without cloud values', () {
    expect(CloudConfig.fromEnvironment.isConfigured, isFalse);
  });

  test('without configuration the app stays offline', () async {
    // The test build has no cloud values (see the test above).
    expect(await initCloud(), isFalse);
    final container = ProviderContainer();
    addTearDown(container.dispose);
    expect(container.read(cloudClientProvider), isNull);
  });
}
