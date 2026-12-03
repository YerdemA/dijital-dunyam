import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/router/routes.dart';
import 'package:dijital_dunyam/core/theme/app_tokens.dart';
import 'package:dijital_dunyam/features/auth/data/auth_providers.dart';
import 'package:dijital_dunyam/features/sync/data/sync_providers.dart';
import 'package:dijital_dunyam/features/sync/domain/sync.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Settings: the optional account and its sync state (cloud builds only).
class AccountSection extends ConsumerWidget {
  const new({super.key});

  static const ValueKey<String> signInKey = ValueKey('account.signIn');
  static const ValueKey<String> signOutKey = ValueKey('account.signOut');
  static const ValueKey<String> syncNowKey = ValueKey('account.syncNow');

  static String statusText(AppLocalizations l10n, SyncStatus status) {
    final last = status.lastSyncedAt?.toLocal();
    return switch (status.phase) {
      SyncPhase.syncing => l10n.syncStatusSyncing,
      SyncPhase.failed => switch (status.failure) {
        SyncFailure.network => l10n.syncStatusOffline,
        SyncFailure.auth => l10n.syncStatusAuth,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          leading: const Icon(Icons.account_circle),
          title: Text(user.email ?? ''),
          subtitle: Text(statusText(l10n, sync)),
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
