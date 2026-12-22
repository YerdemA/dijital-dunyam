import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/layout/breakpoints.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/core/widgets/quick_add_sheet.dart';
import 'package:dijital_dunyam/core/widgets/search_button.dart';
import 'package:dijital_dunyam/features/projects/presentation/active_project_bar.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Adaptive app shell around the tab branches.
///
/// * `< 600`      bottom [NavigationBar] + centered "+" FAB
/// * `600–1199`   [NavigationRail] with the "+" FAB as leading
/// * `>= 1200`    extended rail with an extended "+ Ekle" FAB
///
/// Keyboard: Ctrl+N opens quick add (Esc closes the sheet by default),
/// Ctrl+F the global search (pages with their own search field win).
class AdaptiveScaffold extends StatelessWidget {
  const new({required this.navigationShell, super.key});

  final StatefulNavigationShell navigationShell;

  static const ValueKey<String> fabKey = ValueKey('quickAddFab');

  void _onSelect(int index) {
    navigationShell.goBranch(
      index,
      // Re-tapping the active tab pops it back to its root.
      initialLocation: index == navigationShell.currentIndex,
    );
  }

  /// Readers of an open shared project cannot add to it.
  void _quickAdd(BuildContext context) {
    if (ActiveProjectFrame.canAdd(context)) {
      unawaited(showQuickAddSheet(context));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final destinations = <_Destination>[
      _Destination(Icons.wb_sunny_outlined, Icons.wb_sunny, l10n.navToday),
      _Destination(
        Icons.calendar_month_outlined,
        Icons.calendar_month,
        l10n.navCalendar,
      ),
      _Destination(
        Icons.check_circle_outline,
        Icons.check_circle,
        l10n.navRoutines,
      ),
      _Destination(
        Icons.auto_stories_outlined,
        Icons.auto_stories,
        l10n.navLibrary,
      ),
    ];

    return PageShortcuts(
      onNew: () => _quickAdd(context),
      onSearch: () => SearchButton.open(context),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final sizeClass = WindowSizeClass.fromWidth(constraints.maxWidth);
          return switch (sizeClass) {
            WindowSizeClass.compact => _buildCompact(context, destinations),
            WindowSizeClass.medium ||
            WindowSizeClass.expanded => _buildWithRail(
              context,
              destinations,
              extended: sizeClass == WindowSizeClass.expanded,
            ),
          };
        },
      ),
    );
  }

  Widget _buildCompact(BuildContext context, List<_Destination> items) {
    return Scaffold(
      body: ActiveProjectFrame(child: navigationShell),
      bottomNavigationBar: Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          NavigationBar(
            selectedIndex: navigationShell.currentIndex < 2
                ? navigationShell.currentIndex
                : navigationShell.currentIndex + 1,
            onDestinationSelected: (index) {
              if (index == 2) return;
              _onSelect(index < 2 ? index : index - 1);
            },
            destinations: [
              for (var index = 0; index < items.length; index++) ...[
                if (index == 2)
                  const NavigationDestination(
                    icon: SizedBox.shrink(),
                    label: '',
                  ),
                NavigationDestination(
                  icon: Icon(items[index].icon),
                  selectedIcon: Icon(items[index].selectedIcon),
                  label: items[index].label,
                ),
              ],
            ],
          ),
          Positioned(
            top: AppSpacing.sm,
            child: FloatingActionButton(
              key: fabKey,
              tooltip: context.l10n.quickAddLabel,
              onPressed: () => _quickAdd(context),
              child: const Icon(Icons.add),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWithRail(
    BuildContext context,
    List<_Destination> items, {
    required bool extended,
  }) {
    final l10n = context.l10n;
    final fab = extended
        ? FloatingActionButton.extended(
            key: fabKey,
            elevation: 0,
            onPressed: () => _quickAdd(context),
            icon: const Icon(Icons.add),
            label: Text(l10n.quickAddLabel),
          )
        : FloatingActionButton(
            key: fabKey,
            elevation: 0,
            tooltip: l10n.quickAddLabel,
            onPressed: () => _quickAdd(context),
            child: const Icon(Icons.add),
          );

    return Scaffold(
      body: Row(
        children: [
          SafeArea(
            child: NavigationRail(
              extended: extended,
              minExtendedWidth: AppSizes.railExtendedWidth,
              labelType: extended
                  ? NavigationRailLabelType.none
                  : NavigationRailLabelType.all,
              selectedIndex: navigationShell.currentIndex,
              onDestinationSelected: _onSelect,
              leading: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
                child: fab,
              ),
              destinations: [
                for (final d in items)
                  NavigationRailDestination(
                    icon: Icon(d.icon),
                    selectedIcon: Icon(d.selectedIcon),
                    label: Text(d.label),
                  ),
              ],
            ),
          ),
          const VerticalDivider(width: 1, thickness: 1),
          Expanded(child: ActiveProjectFrame(child: navigationShell)),
        ],
      ),
    );
  }
}

class _Destination {
  const new(this.icon, this.selectedIcon, this.label);

  final IconData icon;
  final IconData selectedIcon;
  final String label;
}
