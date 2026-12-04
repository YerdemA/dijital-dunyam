import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/undo_snack_bar.dart';
import 'package:dijital_dunyam/features/calendar/domain/event.dart';
import 'package:dijital_dunyam/features/calendar/domain/event_repository.dart';
import 'package:material_ui/material_ui.dart';

enum _DeleteScope { onlyThis, series }

/// Keys of the "only this / whole series" sheet.
abstract final class EventDeleteKeys {
  static const ValueKey<String> onlyThis = ValueKey('eventDelete.onlyThis');
  static const ValueKey<String> series = ValueKey('eventDelete.series');
}

/// Deletes [event] with an undo snackbar. For a recurring event opened from
/// one occurrence ([occurrenceStart]), asks first: only this occurrence
/// (EXDATE) or the whole series. Returns whether something was deleted.
Future<bool> deleteEventWithUndo(
  BuildContext context, {
  required EventRepository repository,
  required Event event,
  DateTime? occurrenceStart,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;

  var scope = _DeleteScope.series;
  if (event.rrule != null && occurrenceStart != null) {
    final choice = await showModalBottomSheet<_DeleteScope>(
      context: context,
      useRootNavigator: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => const _DeleteScopeSheet(),
    );
    if (choice == null) return false;
    scope = choice;
  }

  switch (scope) {
    case _DeleteScope.onlyThis:
      await repository.excludeOccurrence(event.id, occurrenceStart!);
      showUndoSnackBar(
        messenger,
        message: l10n.eventOccurrenceDeleted,
        undoLabel: l10n.undo,
        onUndo: () =>
            unawaited(repository.includeOccurrence(event.id, occurrenceStart)),
      );
    case _DeleteScope.series:
      await repository.deleteEvent(event.id);
      showUndoSnackBar(
        messenger,
        message: l10n.eventDeleted,
        undoLabel: l10n.undo,
        onUndo: () => unawaited(repository.restoreEvent(event.id)),
      );
  }
  return true;
}

class _DeleteScopeSheet extends StatelessWidget {
  const new();

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.sm,
            ),
            child: Text(
              l10n.eventDeleteWhich,
              style: context.textTheme.titleMedium,
            ),
          ),
          ListTile(
            key: EventDeleteKeys.onlyThis,
            leading: const Icon(Icons.event_busy_outlined),
            title: Text(l10n.eventDeleteOnlyThis),
            onTap: () => Navigator.of(context).pop(_DeleteScope.onlyThis),
          ),
          ListTile(
            key: EventDeleteKeys.series,
            leading: const Icon(Icons.delete_sweep_outlined),
            title: Text(l10n.eventDeleteSeries),
            onTap: () => Navigator.of(context).pop(_DeleteScope.series),
          ),
        ],
      ),
    );
  }
}

/// Moves or resizes the single (non-repeating) event of [occurrence] to
/// [start]–[end] with an undo snackbar.
Future<void> rescheduleEventWithUndo(
  BuildContext context, {
  required EventRepository repository,
  required EventOccurrence occurrence,
  required DateTime start,
  required DateTime end,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  final original = occurrence.event;
  final moved = !start.isAtSameMomentAs(occurrence.start);
  await repository.updateEvent(original.copyWith(start: start, end: end));
  showUndoSnackBar(
    messenger,
    message: moved ? l10n.calendarEventMoved : l10n.calendarEventResized,
    undoLabel: l10n.undo,
    onUndo: () => unawaited(repository.updateEvent(original)),
  );
}
