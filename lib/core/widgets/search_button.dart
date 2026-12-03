import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// App bar button that opens the global search (Ctrl+F does the same).
class SearchButton extends StatelessWidget {
  const new({super.key});

  static const ValueKey<String> buttonKey = ValueKey('globalSearch');

  /// Opens the global search over the current screen.
  static void open(BuildContext context) =>
      GoRouter.of(context).push<void>(AppRoutes.search).ignore();

  @override
  Widget build(BuildContext context) {
    return IconButton(
      key: buttonKey,
      tooltip: context.l10n.searchTooltip,
      icon: const Icon(Icons.search),
      onPressed: () => open(context),
    );
  }
}
