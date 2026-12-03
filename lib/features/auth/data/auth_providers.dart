import 'dart:async';

import 'package:dijital_dunyam/core/cloud/cloud_providers.dart';
import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/features/auth/data/supabase_auth_repository.dart';
import 'package:dijital_dunyam/features/auth/domain/auth.dart';
import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'auth_providers.g.dart';

/// Accounts, or `null` when this build has no cloud (account UI hidden).
@Riverpod(keepAlive: true)
AuthRepository? authRepository(Ref ref) {
  final client = ref.watch(cloudClientProvider);
  return client == null ? null : SupabaseAuthRepository(client.auth);
}

/// The signed-in account; `null` = guest (or no cloud).
@Riverpod(keepAlive: true)
Stream<AuthUser?> authUser(Ref ref) =>
    ref.watch(authRepositoryProvider)?.watchUser() ?? Stream.value(null);

/// Whenever an account is signed in (sign in, sign up, restored session),
/// this device's rows are given to it and marked for upload.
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
