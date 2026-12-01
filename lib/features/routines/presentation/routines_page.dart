import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/core/widgets/tab_placeholder_page.dart';
import 'package:flutter/material.dart';

class RoutinesPage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return TabPlaceholderPage(
      title: context.l10n.navRoutines,
      icon: Icons.check_circle_outline,
      message: context.l10n.emptyRoutinesMessage,
      accentColor: context.colors.routines,
    );
  }
}
