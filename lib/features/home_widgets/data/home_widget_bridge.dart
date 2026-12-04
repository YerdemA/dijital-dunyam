import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:dijital_dunyam/features/home_widgets/domain/home_widget_snapshot.dart';
import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'home_widget_bridge.g.dart';

/// Home screen widgets of the system (Android for now).
abstract interface class HomeWidgetBridge {
  /// Stores [snapshot] and redraws every widget.
  Future<void> publish(HomeWidgetSnapshot snapshot);

  /// The widget link the app was opened with, if any.
  Future<Uri?> initialLink();

  /// Widget links while the app is running.
  Stream<Uri?> get links;
}

/// Without home screen widgets (Windows, tests).
class NoHomeWidgets implements HomeWidgetBridge {
  const new();

  @override
  Future<void> publish(HomeWidgetSnapshot snapshot) async {}

  @override
  Future<Uri?> initialLink() async => null;

  @override
  Stream<Uri?> get links => const Stream.empty();
}

/// [HomeWidgetBridge] with the home_widget plugin.
// TODO(ios): WidgetKit extension + app group (`HomeWidget.setAppGroupId`).
class PluginHomeWidgets implements HomeWidgetBridge {
  const new();

  /// Android `AppWidgetProvider` classes (in `MainActivity`'s package).
  static const List<String> providers = [
    'TodayWidgetProvider',
    'RoutinesWidgetProvider',
  ];

  static Future<void> save(Map<String, Object> data) async {
    for (final MapEntry(:key, :value) in data.entries) {
      await HomeWidget.saveWidgetData<Object>(key, value);
    }
  }

  static Future<void> redraw() async {
    for (final name in providers) {
      await HomeWidget.updateWidget(androidName: name);
    }
  }

  @override
  Future<void> publish(HomeWidgetSnapshot snapshot) async {
    try {
      await save(snapshot.toData());
      await redraw();
    } on Object catch (e) {
      debugPrint('Updating home widgets failed: $e');
    }
  }

  @override
  Future<Uri?> initialLink() async {
    try {
      return await HomeWidget.initiallyLaunchedFromHomeWidget();
    } on Object catch (e) {
      debugPrint('Reading the widget link failed: $e');
      return null;
    }
  }

  @override
  Stream<Uri?> get links => HomeWidget.widgetClicked;
}

@Riverpod(keepAlive: true)
HomeWidgetBridge homeWidgetBridge(Ref ref) => AppPlatform.supportsHomeWidgets
    ? const PluginHomeWidgets()
    : const NoHomeWidgets();
