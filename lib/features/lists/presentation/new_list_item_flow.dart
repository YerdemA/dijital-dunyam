import 'dart:async';

import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/lists/data/lists_providers.dart';
import 'package:dijital_dunyam/features/lists/domain/collection.dart';
import 'package:dijital_dunyam/features/lists/presentation/list_labels.dart';
import 'package:dijital_dunyam/features/lists/presentation/widgets/collection_dialog.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Key of a list in the "which list?" sheet.
ValueKey<String> pickListTileKey(String id) => ValueKey('pickList.$id');

/// Quick add → "Liste öğesi": opens the new item form of the right list.
///
/// No list yet → create one first; one list → straight to its form;
/// several → ask which one.
Future<void> startNewListItem(BuildContext context) async {
  final repo = ProviderScope.containerOf(
    context,
    listen: false,
  ).read(collectionRepositoryProvider);
  final router = GoRouter.of(context);
  final lists = await repo.getCollections();
  if (!context.mounted) return;

  final String? id;
  if (lists.isEmpty) {
    final result = await showCollectionDialog(context);
    if (result == null) return;
    final created = await repo.createCollection(
      name: result.name,
      template: result.template,
    );
    id = created.id;
  } else if (lists.length == 1) {
    id = lists.single.id;
  } else {
    id = await _pickList(context, lists);
  }
  if (id != null) unawaited(router.push(AppRoutes.newItem(id)));
}

Future<String?> _pickList(BuildContext context, List<Collection> lists) {
  return showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    useSafeArea: true,
    showDragHandle: true,
    isScrollControlled: true,
    builder: (context) => Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.lg),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.xl,
              0,
              AppSpacing.xl,
              AppSpacing.sm,
            ),
            child: Text(
              context.l10n.quickAddPickList,
              style: context.textTheme.titleLarge,
            ),
          ),
          Flexible(
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final c in lists)
                  ListTile(
                    key: pickListTileKey(c.id),
                    leading: Icon(c.template.icon, color: context.colors.lists),
                    title: Text(c.name),
                    subtitle: Text(c.template.label(context.l10n)),
                    onTap: () => Navigator.of(context).pop(c.id),
                  ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
