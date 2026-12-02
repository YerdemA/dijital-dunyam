import 'dart:async';

import 'package:dijital_dunyam/core/utils/time_zones.dart';

/// Runs before every test file (picked up by `flutter test` by name).
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  // Time zone plugin channels never answer in tests; use UTC as the device
  // zone. Tests needing another zone pass it explicitly.
  TimeZones.initForTests();
  await testMain();
}
