import 'dart:async';

import 'package:dijital_dunyam/app.dart';
import 'package:dijital_dunyam/core/notifications/background/background_refresh.dart';
import 'package:dijital_dunyam/core/platform/window_setup.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  setUpWindow();
  runApp(const ProviderScope(child: DijitalDunyamApp()));

  // Android: daily refresh of the notification window. Not awaited so the
  // first frame is not delayed.
  unawaited(
    registerBackgroundRefresh().catchError(
      (Object e) => debugPrint('Background refresh registration failed: $e'),
    ),
  );
}
