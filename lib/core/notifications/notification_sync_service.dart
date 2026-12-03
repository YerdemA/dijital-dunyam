import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/notifications/notification_planner.dart';
import 'package:dijital_dunyam/core/notifications/notification_scheduler.dart';
import 'package:dijital_dunyam/core/notifications/reminder_occurrence.dart';
import 'package:flutter/foundation.dart';

@immutable
class NotificationSyncResult {
  const new({
    required this.scheduled,
    required this.cancelled,
    required this.kept,
    this.failed = 0,
  });

  final int scheduled;
  final int cancelled;
  final int kept;

  /// Items the OS rejected (e.g. became past while syncing). They are
  /// retried on the next sync if still relevant.
  final int failed;

  @override
  String toString() =>
      'NotificationSyncResult(scheduled: $scheduled, cancelled: $cancelled, '
      'kept: $kept, failed: $failed)';
}

/// Reconciles what the OS has scheduled with what the planner wants.
///
/// Runs are serialized: a call made while a run is in progress waits for it
/// and then runs again with fresh data.
class NotificationSyncService {
  new({
    required this._scheduler,
    required this._sources,
    required this._planner,
  });

  final NotificationScheduler _scheduler;
  final List<ReminderSource> _sources;
  final NotificationPlanner _planner;

  Future<void> _last = Future.value();

  Future<NotificationSyncResult> sync() {
    // A failed run must not block the next ones.
    final run = _last
        .then<void>((_) {}, onError: (Object _) {})
        .then((_) => _run());
    _last = run;
    return run;
  }

  Future<NotificationSyncResult> _run() async {
    await _scheduler.initialize();
    final now = clock.now().toUtc();
    final end = now.add(_planner.window);

    final occurrences = <ReminderOccurrence>[
      for (final source in _sources)
        ...await source.occurrencesBetween(now, end),
    ];
    final desired = {for (final o in _planner.plan(occurrences, now)) o.id: o};
    final pending = await _scheduler.pending();

    var cancelled = 0;
    var scheduled = 0;
    var kept = 0;
    var failed = 0;

    // One bad item must not stop the rest.
    for (final entry in pending.entries) {
      final want = desired[entry.key];
      if (want == null || want.fingerprint != entry.value) {
        try {
          await _scheduler.cancel(entry.key);
          cancelled++;
        } on Object catch (e) {
          failed++;
          debugPrint('Notification cancel ${entry.key} failed: $e');
        }
      }
    }
    for (final o in desired.values) {
      if (pending[o.id] == o.fingerprint) {
        kept++;
        continue;
      }
      try {
        await _scheduler.schedule(o);
        scheduled++;
      } on Object catch (e) {
        failed++;
        debugPrint('Notification schedule $o failed: $e');
      }
    }
    return NotificationSyncResult(
      scheduled: scheduled,
      cancelled: cancelled,
      kept: kept,
      failed: failed,
    );
  }
}
