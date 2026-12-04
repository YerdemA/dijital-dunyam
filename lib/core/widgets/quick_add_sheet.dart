import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/calendar/presentation/calendar_view.dart';
import 'package:dijital_dunyam/features/diagrams/presentation/new_diagram_flow.dart';
import 'package:dijital_dunyam/features/lists/presentation/new_list_item_flow.dart';
import 'package:dijital_dunyam/features/tables/presentation/new_grid_flow.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:timezone/timezone.dart' as tz;

/// Opens the quick-add sheet (entry point of the central "+" button) and
/// runs the chosen option with [context] once the sheet is closed.
Future<void> showQuickAddSheet(BuildContext context) async {
  final messenger = ScaffoldMessenger.of(context);
  final comingSoon = context.l10n.comingSoon;
  final option = await showModalBottomSheet<QuickAddOption>(
    context: context,
    // Above the navigation bar, not inside the tab.
    useRootNavigator: true,
    useSafeArea: true,
    builder: (_) => const QuickAddSheet(),
  );
  if (option == null || !context.mounted) return;
  final run = option.run;
  if (run == null) {
    messenger.showSnackBar(SnackBar(content: Text(comingSoon)));
    return;
  }
  await run(context);
}

/// Quick add: one tap per item type. Pops the chosen [QuickAddOption];
/// types whose forms are not built yet show "Yakında".
class QuickAddSheet extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final options = <QuickAddOption>[
      QuickAddOption(
        Icons.sticky_note_2_outlined,
        l10n.quickAddNote,
        colors.notes,
        run: (context) => GoRouter.of(context).push(AppRoutes.newNote),
      ),
      QuickAddOption(
        Icons.task_alt,
        l10n.quickAddTask,
        colors.tasks,
        run: (context) => GoRouter.of(context).push(AppRoutes.newTask()),
      ),
      QuickAddOption(
        Icons.event_outlined,
        l10n.quickAddEvent,
        colors.calendar,
        run: (context) => GoRouter.of(
          context,
        ).push(AppRoutes.newEvent(CalendarView.dayOf(clock.now(), tz.local))),
      ),
      QuickAddOption(
        Icons.check_circle_outline,
        l10n.quickAddRoutine,
        colors.routines,
        run: (context) => GoRouter.of(context).push(AppRoutes.newRoutine),
      ),
      QuickAddOption(
        Icons.bookmark_add_outlined,
        l10n.quickAddListItem,
        colors.lists,
        run: startNewListItem,
      ),
      QuickAddOption(
        Icons.cake_outlined,
        l10n.quickAddBirthday,
        colors.birthdays,
        run: (context) => GoRouter.of(context).push(AppRoutes.newPerson),
      ),
      QuickAddOption(
        Icons.table_chart_outlined,
        l10n.quickAddTable,
        colors.tables,
        run: startNewGrid,
      ),
      QuickAddOption(
        Icons.account_tree_outlined,
        l10n.quickAddDiagram,
        colors.diagrams,
        run: startNewDiagram,
      ),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
            child: Text(
              l10n.quickAddTitle,
              style: context.textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            children: [
              for (final option in options)
                FractionallySizedBox(
                  widthFactor: 1 / 3,
                  child: _QuickAddTile(option: option),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One quick-add item type.
class QuickAddOption {
  const new(this.icon, this.label, this.color, {this.run});

  final IconData icon;
  final String label;
  final Color color;

  /// What choosing it does (with the context that opened the sheet);
  /// `null` = not available yet ("Yakında").
  final Future<void> Function(BuildContext context)? run;
}

class _QuickAddTile extends StatelessWidget {
  const new({required this.option});

  final QuickAddOption option;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: InkWell(
        borderRadius: context.shapes.mdAll,
        onTap: () => Navigator.of(context).pop(option),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.minTapTarget),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                CircleAvatar(
                  backgroundColor: option.color.withValues(alpha: 0.15),
                  foregroundColor: option.color,
                  child: Icon(option.icon),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  option.label,
                  textAlign: TextAlign.center,
                  style: context.textTheme.labelLarge,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
