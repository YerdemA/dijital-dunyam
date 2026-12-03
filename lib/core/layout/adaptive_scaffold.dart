import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/layout/breakpoints.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/widgets/page_shortcuts.dart';
import 'package:dijital_dunyam/core/widgets/quick_add_sheet.dart';
import 'package:dijital_dunyam/core/widgets/search_button.dart';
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
      onNew: () => showQuickAddSheet(context),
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
      body: navigationShell,
      floatingActionButton: FloatingActionButton(
        key: fabKey,
        tooltip: context.l10n.quickAddLabel,
        onPressed: () => showQuickAddSheet(context),
        child: const Icon(Icons.add),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      bottomNavigationBar: NavigationBar(
        selectedIndex: navigationShell.currentIndex,
        onDestinationSelected: _onSelect,
        destinations: [
          for (final d in items)
            NavigationDestination(
              icon: Icon(d.icon),
              selectedIcon: Icon(d.selectedIcon),
              label: d.label,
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
            onPressed: () => showQuickAddSheet(context),
            icon: const Icon(Icons.add),
            label: Text(l10n.quickAddLabel),
          )
        : FloatingActionButton(
            key: fabKey,
            elevation: 0,
            tooltip: l10n.quickAddLabel,
            onPressed: () => showQuickAddSheet(context),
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
          Expanded(child: navigationShell),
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
