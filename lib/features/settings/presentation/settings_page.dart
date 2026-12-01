import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/widgets/empty_state.dart';
import 'package:flutter/material.dart';

class SettingsPage extends StatelessWidget {
  const new({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.l10n.settingsTitle)),
      body: EmptyState(
        icon: Icons.settings_outlined,
        message: context.l10n.emptySettingsMessage,
      ),
    );
  }
}
