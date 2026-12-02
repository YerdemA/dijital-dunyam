import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Opens the quick-add sheet (entry point of the central "+" button).
Future<void> showQuickAddSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    // Above the navigation bar, not inside the tab.
    useRootNavigator: true,
    useSafeArea: true,
    builder: (_) => const QuickAddSheet(),
  );
}

/// Quick add: one tap per item type. Forms are wired in their module phases;
/// until then a "Yakında" snackbar is shown.
class QuickAddSheet extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = context.colors;
    final options = <_QuickAddOption>[
      _QuickAddOption(
        Icons.sticky_note_2_outlined,
        l10n.quickAddNote,
        colors.notes,
        route: AppRoutes.newNote,
      ),
      _QuickAddOption(
        Icons.event_outlined,
        l10n.quickAddEvent,
        colors.calendar,
      ),
      _QuickAddOption(
        Icons.check_circle_outline,
        l10n.quickAddRoutine,
        colors.routines,
      ),
      _QuickAddOption(
        Icons.bookmark_add_outlined,
        l10n.quickAddListItem,
        colors.lists,
      ),
      _QuickAddOption(
        Icons.cake_outlined,
        l10n.quickAddBirthday,
        colors.birthdays,
      ),
      _QuickAddOption(
        Icons.table_chart_outlined,
        l10n.quickAddTable,
        colors.tables,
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

class _QuickAddOption {
  const new(this.icon, this.label, this.color, {this.route});

  final IconData icon;
  final String label;
  final Color color;

  /// Where the option leads; `null` = not available yet ("Yakında").
  final String? route;
}

class _QuickAddTile extends StatelessWidget {
  const new({required this.option});

  final _QuickAddOption option;

  void _onTap(BuildContext context) {
    final route = option.route;
    if (route != null) {
      final router = GoRouter.of(context);
      Navigator.of(context).pop();
      unawaited(router.push(route));
      return;
    }
    final messenger = ScaffoldMessenger.of(context);
    final text = context.l10n.comingSoon;
    Navigator.of(context).pop();
    messenger.showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xs),
      child: InkWell(
        borderRadius: context.shapes.mdAll,
        onTap: () => _onTap(context),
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
