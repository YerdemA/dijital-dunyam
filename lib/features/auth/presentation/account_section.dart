import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/core/theme/theme_context.dart';
import 'package:dijital_dunyam/features/auth/data/account_deletion.dart';
import 'package:dijital_dunyam/features/auth/data/auth_providers.dart';
import 'package:dijital_dunyam/features/auth/domain/auth.dart';
import 'package:dijital_dunyam/features/auth/presentation/foreign_data_dialog.dart';
import 'package:dijital_dunyam/features/sync/data/sync_providers.dart';
import 'package:dijital_dunyam/features/sync/domain/sync.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Settings: the optional account and its sync state (cloud builds only).
class AccountSection extends ConsumerWidget {
  const new({super.key});

  static const ValueKey<String> signInKey = ValueKey('account.signIn');
  static const ValueKey<String> signOutKey = ValueKey('account.signOut');
  static const ValueKey<String> syncNowKey = ValueKey('account.syncNow');
  static const ValueKey<String> deleteKey = ValueKey('account.delete');
  static const ValueKey<String> deleteWipeKey = ValueKey('account.deleteWipe');
  static const ValueKey<String> deleteConfirmKey = ValueKey(
    'account.deleteConfirm',
  );

  /// Irreversible, so a confirmation dialog (not an undo snackbar).
  static Future<void> _confirmDelete(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    var wipe = false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text(l10n.accountDeleteTitle),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(l10n.accountDeleteBody),
              const SizedBox(height: AppSpacing.md),
              CheckboxListTile(
                key: deleteWipeKey,
                contentPadding: EdgeInsets.zero,
                value: wipe,
                onChanged: (v) => setState(() => wipe = v ?? false),
                title: Text(l10n.accountDeleteWipeDevice),
                subtitle: Text(l10n.accountDeleteWipeDeviceHint),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              key: deleteConfirmKey,
              style: FilledButton.styleFrom(
                backgroundColor: context.colorScheme.error,
                foregroundColor: context.colorScheme.onError,
              ),
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(l10n.accountDeleteConfirm),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    final deletion = ref.read(accountDeletionProvider);
    if (deletion == null) return;
    try {
      await deletion.delete(wipeDevice: wipe);
      messenger.showSnackBar(SnackBar(content: Text(l10n.accountDeleted)));
    } on AuthException catch (e) {
      debugPrint('Account deletion failed: $e');
      messenger.showSnackBar(SnackBar(content: Text(l10n.accountDeleteFailed)));
    }
  }

  static String statusText(AppLocalizations l10n, SyncStatus status) {
    final last = status.lastSyncedAt?.toLocal();
    return switch (status.phase) {
      SyncPhase.syncing => l10n.syncStatusSyncing,
      SyncPhase.failed => switch (status.failure) {
        SyncFailure.network => l10n.syncStatusOffline,
        SyncFailure.auth => l10n.syncStatusAuth,
        SyncFailure.quota => l10n.syncStatusQuota,
        _ => l10n.syncStatusError,
      },
      SyncPhase.idle || SyncPhase.off =>
        last == null ? l10n.syncStatusNever : l10n.syncStatusLast(last, last),
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final user = ref.watch(authUserProvider).value;

    if (user == null) {
      return ListTile(
        key: signInKey,
        leading: const Icon(Icons.account_circle_outlined),
        title: Text(l10n.accountSignInTitle),
        subtitle: Text(l10n.accountSignInSubtitle),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => context.push(AppRoutes.signIn),
      );
    }

    final sync = ref.watch(syncControllerProvider);
    final syncing = sync.phase == SyncPhase.syncing;
    final foreign = ref.watch(foreignRowCountProvider).value ?? 0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: const Icon(Icons.account_circle),
          title: Text(user.email ?? ''),
          subtitle: Text(statusText(l10n, sync)),
        ),
        if (foreign > 0)
          ListTile(
            key: ForeignDataKeys.tile,
            leading: Icon(
              Icons.warning_amber_rounded,
              color: context.colorScheme.error,
            ),
            title: Text(l10n.foreignDataTile(foreign)),
            subtitle: Text(l10n.foreignDataTileSubtitle),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => resolveForeignData(context, ref, user.id),
          ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
          child: Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              FilledButton.tonalIcon(
                key: syncNowKey,
                onPressed: syncing
                    ? null
                    : () => ref.read(syncControllerProvider.notifier).syncNow(),
                icon: const Icon(Icons.sync),
                label: Text(l10n.syncNow),
              ),
              TextButton(
                key: signOutKey,
                onPressed: () async {
                  final messenger = ScaffoldMessenger.of(context);
                  await ref.read(authRepositoryProvider)?.signOut();
                  messenger.showSnackBar(
                    SnackBar(content: Text(l10n.accountSignedOut)),
                  );
                },
                child: Text(l10n.accountSignOut),
              ),
              TextButton(
                key: deleteKey,
                style: TextButton.styleFrom(
                  foregroundColor: context.colorScheme.error,
                ),
                onPressed: () => _confirmDelete(context, ref),
                child: Text(l10n.accountDelete),
              ),
            ],
          ),
        ),
        if (syncing)
          const Padding(
            padding: EdgeInsets.only(top: AppSpacing.sm),
            child: LinearProgressIndicator(),
          ),
      ],
    );
  }
}
