import 'dart:async';

import 'package:dijital_dunyam/core/l10n/app_language.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/features/settings/presentation/language_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Settings: the app's language (device, Türkçe, English).
class LanguageTile extends ConsumerWidget {
  const new({super.key});

  static const ValueKey<String> tileKey = ValueKey('language.tile');
  static ValueKey<String> optionKey(AppLanguage l) =>
      ValueKey('language.${l.name}');

  static String label(AppLocalizations l10n, AppLanguage language) =>
      switch (language) {
        AppLanguage.system => l10n.languageSystem,
        AppLanguage.tr => l10n.languageTurkish,
        AppLanguage.en => l10n.languageEnglish,
      };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final language = ref.watch(languageControllerProvider);
    return PopupMenuButton<AppLanguage>(
      key: tileKey,
      onSelected: (l) =>
          unawaited(ref.read(languageControllerProvider.notifier).set(l)),
      itemBuilder: (context) => [
        for (final l in AppLanguage.values)
          CheckedPopupMenuItem(
            key: optionKey(l),
            value: l,
            checked: l == language,
            child: Text(label(l10n, l)),
          ),
      ],
      child: ListTile(
        leading: const Icon(Icons.translate),
        title: Text(l10n.languageLabel),
        subtitle: Text(label(l10n, language)),
      ),
    );
  }
}
