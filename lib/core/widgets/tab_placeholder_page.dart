import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/widgets/empty_state.dart';
import 'package:dijital_dunyam/core/widgets/quick_add_sheet.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Temporary tab screen used in Faz 0: app bar + empty state.
class TabPlaceholderPage extends StatelessWidget {
  const new({
    required this.title,
    required this.icon,
    required this.message,
    this.accentColor,
    super.key,
  });

  final String title;
  final IconData icon;
  final String message;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: l10n.settingsTitle,
            icon: const Icon(Icons.account_circle_outlined),
            onPressed: () => context.push(AppRoutes.settings),
          ),
        ],
      ),
      body: Scrollbar(
        child: EmptyState(
          icon: icon,
          message: message,
          accentColor: accentColor,
          actionLabel: l10n.emptyAddFirst,
          onAction: () => showQuickAddSheet(context),
        ),
      ),
    );
  }
}
