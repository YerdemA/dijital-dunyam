import 'dart:async';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/empty_state.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/core/widgets/search_button.dart';
import 'package:dijital_dunyam/core/widgets/undo_snack_bar.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_view.dart';
import 'package:dijital_dunyam/features/calendar/presentation/event_labels.dart';
import 'package:dijital_dunyam/features/routines/data/routines_providers.dart';
import 'package:dijital_dunyam/features/routines/domain/routine.dart';
import 'package:dijital_dunyam/features/routines/presentation/routine_labels.dart';
import 'package:dijital_dunyam/features/routines/presentation/routines_providers.dart';
import 'package:dijital_dunyam/features/routines/presentation/widgets/routine_check_button.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

/// Today's routines (check them off, streak, last 7 days), then the ones not
/// due today.
class RoutinesPage extends ConsumerWidget {
  const new({super.key});

  static const ValueKey<String> newRoutineKey = ValueKey('routines.new');
  static const ValueKey<String> progressKey = ValueKey('routines.progress');
  static ValueKey<String> cardKey(String id) => ValueKey('routines.card.$id');
  static ValueKey<String> checkKey(String id, int slot) =>
      ValueKey('routines.check.$id.$slot');

  Future<void> _create(BuildContext context) async {
    await GoRouter.of(context).push(AppRoutes.newRoutine);
  }

  Future<void> _openMenu(
    BuildContext context,
    WidgetRef ref,
    Routine routine,
    Offset position,
  ) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(routineRepositoryProvider);
    final overlay =
        Overlay.of(context, rootOverlay: true).context.findRenderObject()!
            as RenderBox;
    final delete = await showMenu<bool>(
      context: context,
      useRootNavigator: true,
      position: RelativeRect.fromRect(
        position & Size.zero,
        Offset.zero & overlay.size,
      ),
      items: [
        PopupMenuItem(
          value: true,
          child: ListTile(
            leading: const Icon(Icons.delete_outline),
            title: Text(l10n.routineDelete),
          ),
        ),
      ],
    );
    if (delete != true) return;
    await repo.deleteRoutine(routine.id);
    showUndoSnackBar(
      messenger,
      message: l10n.routineDeleted,
      undoLabel: l10n.undo,
      onUndo: () => unawaited(repo.restoreRoutine(routine.id)),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final routines = ref.watch(routinesProvider);
    final checks = ref.watch(routineChecksProvider);
    final today = CalendarView.dayOf(clock.now(), tz.local);
    final repo = ref.read(routineRepositoryProvider);

    Widget card(RoutineDayEntry entry, {required bool due}) => Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.editorMaxWidth),
        child: _RoutineCard(
          key: cardKey(entry.routine.id),
          entry: entry,
          due: due,
          onTap: () =>
              GoRouter.of(context).push(AppRoutes.routine(entry.routine.id)),
          onMenu: (position) =>
              _openMenu(context, ref, entry.routine, position),
          onToggle: (slot, {required done}) => unawaited(
            repo.setDone(entry.routine.id, today, slot, done: done),
          ),
        ),
      ),
    );

    final Widget body;
    switch ((routines, checks)) {
      case (AsyncData(value: final list), _) when list.isEmpty:
        body = EmptyState(
          icon: Icons.check_circle_outline,
          message: l10n.emptyRoutinesMessage,
          accentColor: context.colors.routines,
          actionLabel: l10n.emptyAddFirst,
          onAction: () => _create(context),
        );
      case (AsyncData(value: final list), AsyncData(value: final all)):
        final view = routinesOn(list, all, today);
        final slots = [for (final e in view.due) ...e.slots];
        final done = slots.where((s) => s.done).length;
        body = Scrollbar(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.xxxl * 2,
            ),
            children: [
              if (view.due.isNotEmpty) ...[
                _Header(
                  title: l10n.routinesToday(EventLabels.dayTitle(l10n, today)),
                  trailing: Text(
                    l10n.routinesProgress(done, slots.length),
                    key: progressKey,
                    style: context.textTheme.labelLarge?.copyWith(
                      color: context.colors.routines,
                    ),
                  ),
                ),
                if (done == slots.length)
                  Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.md),
                    child: Center(
                      child: Text(
                        l10n.routinesAllDone,
                        style: context.textTheme.bodyMedium?.copyWith(
                          color: context.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                for (final e in view.due) card(e, due: true),
              ],
              if (view.other.isNotEmpty) ...[
                _Header(title: l10n.routinesNotToday),
                for (final e in view.other) card(e, due: false),
              ],
            ],
          ),
        );
      case (AsyncError(:final error), _) || (_, AsyncError(:final error)):
        body = Center(child: Text('$error'));
      case _:
        body = const SizedBox.shrink();
    }

    return PageShortcuts(
      onNew: () => _create(context),
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.navRoutines),
          actions: [
            const SearchButton(),
            IconButton(
              key: newRoutineKey,
              tooltip: l10n.newRoutine,
              icon: const Icon(Icons.add),
              onPressed: () => _create(context),
            ),
            IconButton(
              tooltip: l10n.settingsTitle,
              icon: const Icon(Icons.account_circle_outlined),
              onPressed: () => context.push(AppRoutes.settings),
            ),
          ],
        ),
        body: body,
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const new({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.editorMaxWidth),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.xs,
            AppSpacing.lg,
            AppSpacing.xs,
            AppSpacing.sm,
          ),
          child: Row(
            children: [
              Expanded(child: Text(title, style: context.textTheme.titleSmall)),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

class _RoutineCard extends StatelessWidget {
  const new({
    required this.entry,
    required this.due,
    required this.onTap,
    required this.onMenu,
    required this.onToggle,
    super.key,
  });

  final RoutineDayEntry entry;
  final bool due;
  final VoidCallback onTap;
  final ValueChanged<Offset> onMenu;
  final void Function(int slot, {required bool done}) onToggle;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final routine = entry.routine;
    final color = routine.color.resolve(context);
    final muted = context.colorScheme.onSurfaceVariant;
    final single = entry.slots.length == 1;

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      // The card opens the routine: screen readers name it (its texts stay
      // separate nodes next to the check button).
      child: Semantics(
        label: routine.name,
        child: GestureDetector(
          onSecondaryTapDown: (d) => onMenu(d.globalPosition),
          onLongPressStart: (d) => onMenu(d.globalPosition),
          child: Card(
            margin: EdgeInsets.zero,
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.md,
                  AppSpacing.sm,
                  AppSpacing.md,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: color.withValues(alpha: 0.15),
                          foregroundColor: color,
                          child: Icon(routine.icon.data),
                        ),
                        const SizedBox(width: AppSpacing.md),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: AppSpacing.xs,
                            children: [
                              Text(
                                routine.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.textTheme.titleMedium,
                              ),
                              Text(
                                RoutineLabels.summary(l10n, routine),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.textTheme.bodySmall?.copyWith(
                                  color: muted,
                                ),
                              ),
                              // Wraps with large text instead of overflowing.
                              Wrap(
                                spacing: AppSpacing.md,
                                runSpacing: AppSpacing.xs,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  _WeekDots(week: entry.week, color: color),
                                  if (entry.goal case final goal?)
                                    _Goal(
                                      label: RoutineLabels.goal(
                                        l10n,
                                        routine,
                                        goal.done,
                                      ),
                                      met: goal.met,
                                      color: color,
                                    ),
                                  if (entry.streak > 0)
                                    _Streak(
                                      label: RoutineLabels.streak(
                                        l10n,
                                        routine,
                                        entry.streak,
                                      ),
                                      color: color,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (due && single)
                          RoutineCheckButton(
                            key: RoutinesPage.checkKey(
                              routine.id,
                              entry.slots.single.slot,
                            ),
                            name: routine.name,
                            done: entry.slots.single.done,
                            color: color,
                            onChanged: (done) =>
                                onToggle(entry.slots.single.slot, done: done),
                          ),
                      ],
                    ),
                    if (due && !single)
                      Padding(
                        padding: const EdgeInsets.only(
                          top: AppSpacing.sm,
                          right: AppSpacing.sm,
                        ),
                        child: RoutineSlotChips(
                          name: routine.name,
                          slots: entry.slots,
                          color: color,
                          keyOf: (slot) =>
                              RoutinesPage.checkKey(routine.id, slot),
                          onToggle: onToggle,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WeekDots extends StatelessWidget {
  const new({required this.week, required this.color});

  final List<({DateTime day, RoutineDayStatus status})> week;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final scheme = context.colorScheme;
    final dueDays = week.where((w) => w.status != RoutineDayStatus.notDue);
    final done = dueDays.where((w) => w.status == RoutineDayStatus.done);
    return Semantics(
      label: context.l10n.routineWeekSummary(done.length, dueDays.length),
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: AppSpacing.xs,
        children: [
          for (final w in week)
            Container(
              width: AppSizes.previewDot,
              height: AppSizes.previewDot,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: switch (w.status) {
                  RoutineDayStatus.done => color,
                  RoutineDayStatus.partial => color.withValues(alpha: 0.4),
                  RoutineDayStatus.notDue => scheme.surfaceContainerHighest,
                  RoutineDayStatus.missed || RoutineDayStatus.pending => null,
                },
                border: switch (w.status) {
                  RoutineDayStatus.missed => Border.all(color: scheme.outline),
                  RoutineDayStatus.pending => Border.all(color: color),
                  _ => null,
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// "Bu hafta 2/4" (and a filled flag once the goal is met).
class _Goal extends StatelessWidget {
  const new({required this.label, required this.met, required this.color});

  final String label;
  final bool met;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = met ? '$label · ${context.l10n.routineGoalMet}' : label;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: [
        Icon(
          met ? Icons.flag : Icons.flag_outlined,
          size: AppSizes.iconXs,
          color: color,
        ),
        Text(
          text,
          style: context.textTheme.labelMedium?.copyWith(color: color),
        ),
      ],
    );
  }
}

class _Streak extends StatelessWidget {
  const new({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: AppSpacing.xs,
      children: [
        Icon(Icons.local_fire_department, size: AppSizes.iconXs, color: color),
        Text(
          label,
          style: context.textTheme.labelMedium?.copyWith(color: color),
        ),
      ],
    );
  }
}
