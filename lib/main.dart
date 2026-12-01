import 'package:dijital_dunyam/app.dart';
import 'package:dijital_dunyam/core/platform/window_setup.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  setUpWindow();
  runApp(const ProviderScope(child: DijitalDunyamApp()));
}
