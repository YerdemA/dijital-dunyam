import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/database_providers.dart';
import 'package:dijital_dunyam/features/auth/data/auth_providers.dart';
import 'package:dijital_dunyam/features/auth/domain/auth.dart';
import 'package:dijital_dunyam/features/lists/data/cover_store.dart';
import 'package:dijital_dunyam/features/lists/data/lists_providers.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'account_deletion.g.dart';

/// Deletes the signed-in account (cloud) and decides what happens to this
/// device's data.
class AccountDeletion {
  new(this._auth, this._db, this._covers);

  final AuthRepository _auth;
  final AppDatabase _db;
  final CoverStore _covers;

  /// [wipeDevice]: also delete every record and cover on this device;
  /// otherwise they stay as guest data. Throws [AuthException].
  Future<void> delete({required bool wipeDevice}) async {
    final user = _auth.currentUser;
    if (user == null) return;
    await _auth.deleteAccount();
    if (wipeDevice) {
      await _db.wipeUserData();
      for (final name in (await _covers.list()).keys) {
        await _covers.delete(name);
      }
    } else {
      await _db.releaseAccountData(user.id);
    }
  }
}

/// `null` without a cloud.
@Riverpod(keepAlive: true)
AccountDeletion? accountDeletion(Ref ref) {
  final auth = ref.watch(authRepositoryProvider);
  if (auth == null) return null;
  return AccountDeletion(
    auth,
    ref.watch(appDatabaseProvider),
    ref.watch(coverStoreProvider),
  );
}
