import 'package:dijital_dunyam/features/sync/domain/sync.dart';
import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// [SyncRemote] on Supabase: PostgREST tables + the private `covers` bucket
/// (`supabase/migrations/`; RLS keeps every user to their own rows/folder).
class SupabaseSyncRemote implements SyncRemote {
  new(this._client);

  final SupabaseClient _client;

  static const String bucket = 'covers';
  static const int _listPage = 1000;

  StorageFileApi get _covers => _client.storage.from(bucket);

  @override
  Future<void> upsert(String table, List<Map<String, Object?>> rows) =>
      _guard(() => _client.from(table).upsert(rows, onConflict: 'id'));

  @override
  Future<List<Map<String, Object?>>> changes(
    String table, {
    required SyncCursor? after,
    required int limit,
  }) => _guard(() async {
    var query = _client.from(table).select();
    if (after != null) {
      query = after.id.isEmpty
          ? query.gt('server_updated_at', after.at)
          : query.or(
              'server_updated_at.gt.${after.at},'
              'and(server_updated_at.eq.${after.at},id.gt.${after.id})',
            );
    }
    final rows = await query
        .order('server_updated_at', ascending: true)
        .order('id', ascending: true)
        .limit(limit);
    return [for (final r in rows) Map<String, Object?>.from(r)];
  });

  @override
  Future<Map<String, DateTime>> listCovers(String userId) => _guard(() async {
    final files = <String, DateTime>{};
    for (var offset = 0; ; offset += _listPage) {
      final page = await _covers.list(
        path: userId,
        searchOptions: SearchOptions(limit: _listPage, offset: offset),
      );
      for (final f in page) {
        // Folders have no id.
        if (f.id == null) continue;
        files[f.name] =
            DateTime.tryParse(f.createdAt ?? '')?.toUtc() ??
            DateTime.now().toUtc();
      }
      if (page.length < _listPage) return files;
    }
  });

  @override
  Future<void> uploadCover(String userId, String name, Uint8List bytes) =>
      _guard(
        () => _covers.uploadBinary(
          '$userId/$name',
          bytes,
          fileOptions: FileOptions(
            contentType: coverMimeType(name),
            upsert: true,
          ),
        ),
      );

  @override
  Future<Uint8List?> downloadCover(String userId, String name) async {
    try {
      return await _guard(() => _covers.download('$userId/$name'));
    } on SyncException catch (e) {
      if (e.failure == SyncFailure.network) rethrow;
      debugPrint('Sync: cover $name not downloaded: $e');
      return null;
    }
  }

  @override
  Future<void> deleteCovers(String userId, List<String> names) =>
      _guard(() => _covers.remove([for (final n in names) '$userId/$n']));

  /// Content type the bucket accepts (`allowed_mime_types`).
  @visibleForTesting
  static String coverMimeType(String name) {
    final dot = name.lastIndexOf('.');
    final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
    return switch (ext) {
      'png' => 'image/png',
      'webp' => 'image/webp',
      'gif' => 'image/gif',
      'bmp' => 'image/bmp',
      'heic' => 'image/heic',
      _ => 'image/jpeg',
    };
  }

  /// Supabase / HTTP errors → [SyncException].
  static Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on SyncException {
      rethrow;
    } on AuthException catch (e) {
      throw SyncException(
        e is AuthRetryableFetchException
            ? SyncFailure.network
            : SyncFailure.auth,
        e.message,
      );
    } on PostgrestException catch (e) {
      throw SyncException(
        e.code == 'PGRST301' || e.code == '401' || e.code == '42501'
            ? SyncFailure.auth
            : SyncFailure.server,
        '${e.code}: ${e.message}',
      );
    } on StorageException catch (e) {
      throw SyncException(
        e.statusCode == '401' || e.statusCode == '403'
            ? SyncFailure.auth
            : SyncFailure.server,
        '${e.statusCode}: ${e.message}',
      );
    } on Exception catch (e) {
      // Socket / HTTP client errors: offline or unreachable.
      throw SyncException(SyncFailure.network, '$e');
    }
  }
}
