import 'package:dijital_dunyam/core/cloud/cloud_config.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

part 'cloud_providers.g.dart';

/// Set once [Supabase.initialize] succeeded. `Supabase.instance` only
/// asserts in debug builds, so readiness is tracked here.
bool _cloudReady = false;

/// Starts the Supabase client when [config] is set. Needs no network: the
/// stored session is read from the device. Failure leaves the app offline.
///
/// Returns whether the cloud is available for this run.
Future<bool> initCloud({
  CloudConfig config = CloudConfig.fromEnvironment,
}) async {
  if (!config.isConfigured) return false;
  try {
    await Supabase.initialize(
      url: config.url,
      publishableKey: config.publishableKey,
    );
    _cloudReady = true;
    debugPrint('Cloud ready (${Uri.parse(config.url).host}).');
    return true;
  } on Object catch (e, s) {
    debugPrint('Cloud init failed, staying offline: $e\n$s');
    return false;
  }
}

/// The Supabase client, or `null` when the cloud is not configured (offline
/// build, tests). Override in tests that need a client.
@Riverpod(keepAlive: true)
SupabaseClient? cloudClient(Ref ref) =>
    _cloudReady ? Supabase.instance.client : null;
