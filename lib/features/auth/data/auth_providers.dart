import 'dart:async';

import 'package:dijital_dunyam/core/cloud/cloud_config.dart';
import 'package:dijital_dunyam/core/cloud/cloud_providers.dart';
import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/core/l10n/app_language.dart';
import 'package:dijital_dunyam/core/l10n/generated/app_localizations.dart';
import 'package:dijital_dunyam/core/links/app_links.dart';
import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:dijital_dunyam/features/auth/data/google_sign_in_flow.dart';
import 'package:dijital_dunyam/features/auth/data/supabase_auth_repository.dart';
import 'package:dijital_dunyam/features/auth/domain/auth.dart';
import 'package:drift/drift.dart' show TableUpdateQuery;
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'auth_providers.g.dart';

/// Accounts, or `null` when this build has no cloud (account UI hidden).
@Riverpod(keepAlive: true)
AuthRepository? authRepository(Ref ref) {
  final client = ref.watch(cloudClientProvider);
  if (client == null) return null;
  return SupabaseAuthRepository(client, google: _googleFlow(ref));
}

GoogleSignInFlow? _googleFlow(Ref ref) {
  const config = CloudConfig.fromEnvironment;
  if (!config.hasGoogle) return null;
  if (AppPlatform.supportsNativeGoogleSignIn) {
    return NativeGoogleSignInFlow(config.googleWebClientId);
  }
  if (AppPlatform.supportsBrowserSignIn) {
    // Built outside a widget: the language chosen for such texts.
    final l10n = lookupAppLocalizations(AppLocales.current);
    return BrowserGoogleSignInFlow(
      ref.watch(linkOpenerProvider),
      pageTitle: l10n.authBrowserDoneTitle,
      pageBody: l10n.authBrowserDoneBody,
    );
  }
  return null;
}

/// The signed-in account; `null` = guest (or no cloud).
@Riverpod(keepAlive: true)
Stream<AuthUser?> authUser(Ref ref) =>
    ref.watch(authRepositoryProvider)?.watchUser() ?? Stream.value(null);

/// Whenever an account is signed in (sign in, sign up, restored session),
/// this device's guest rows are given to it and marked for upload.
///
/// Read once at startup (`main.dart`).
@Riverpod(keepAlive: true)
void accountDataClaimer(Ref ref) {
  ref.listen(authUserProvider, (previous, next) {
    final user = next.value;
    if (user == null || user.id == previous?.value?.id) return;
    unawaited(
      ref
          .read(appDatabaseProvider)
          .claimLocalData(user.id)
          .then(
            (n) => debugPrint('Account ${user.id}: $n local rows claimed.'),
            onError: (Object e) => debugPrint('Claiming local data failed: $e'),
          ),
    );
  }, fireImmediately: true);
}

/// Rows another account left on this device (see
/// `AppDatabase.foreignRowCount`) and what to do with them.
class ForeignData {
  new(this._db);

  final AppDatabase _db;

  Future<int> count(String userId) => _db.foreignRowCount(userId);

  /// Live count for [userId] (re-read whenever a synced table changes).
  Stream<int> watchCount(String userId) async* {
    yield await count(userId);
    await for (final _ in _db.tableUpdates(
      TableUpdateQuery.onAllTables(_db.syncedTables),
    )) {
      yield await count(userId);
    }
  }

  /// The rows join [userId]'s account (uploaded next sync).
  Future<void> move(String userId) => _db.claimForeignData(userId);

  /// The rows are deleted from this device (the other account keeps what it
  /// synced).
  Future<void> remove(String userId) => _db.deleteForeignData(userId);
}

@Riverpod(keepAlive: true)
ForeignData foreignData(Ref ref) => ForeignData(ref.watch(appDatabaseProvider));

/// How many rows of another account wait for a decision (0 when signed out).
@riverpod
Stream<int> foreignRowCount(Ref ref) {
  final user = ref.watch(authUserProvider).value;
  if (user == null) return Stream.value(0);
  return ref.watch(foreignDataProvider).watchCount(user.id).distinct();
}
