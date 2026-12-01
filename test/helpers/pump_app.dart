import 'package:dijital_dunyam/app.dart';
import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/core/notifications/notification_providers.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fakes.dart';

/// Test doubles used by [PumpApp.pumpAppAt]; read them back in assertions.
class TestDeps {
  new({
    FakeNotificationScheduler? scheduler,
    InMemoryReminderRepository? reminders,
  }) : scheduler = scheduler ?? FakeNotificationScheduler(),
       reminders = reminders ?? InMemoryReminderRepository();

  final FakeNotificationScheduler scheduler;
  final InMemoryReminderRepository reminders;
}

extension PumpApp on WidgetTester {
  /// Pumps the whole app at a logical window [size] with fake platform
  /// services (no SQLite, no OS notifications).
  Future<TestDeps> pumpAppAt(Size size, {TestDeps? deps}) async {
    final d = deps ?? TestDeps();
    view
      ..devicePixelRatio = 1
      ..physicalSize = size;
    addTearDown(view.reset);
    await pumpWidget(
      ProviderScope(
        overrides: [
          reminderRepositoryProvider.overrideWithValue(d.reminders),
          notificationSchedulerProvider.overrideWithValue(d.scheduler),
        ],
        child: const DijitalDunyamApp(),
      ),
    );
    await pumpAndSettle();
    return d;
  }

  /// Resizes the test window and settles.
  Future<void> resizeTo(Size size) async {
    view.physicalSize = size;
    await pumpAndSettle();
  }
}
