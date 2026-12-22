import 'dart:async';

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

  /// SQLSTATE `configuration_limit_exceeded`: the row quota trigger.
  @visibleForTesting
  static const String quotaErrorCode = '53400';

  StorageFileApi get _covers => _client.storage.from(bucket);

  @override
  Future<void> upsert(String table, List<Map<String, Object?>> rows) =>
      _guard(() => _client.from(table).upsert(rows, onConflict: 'id'));

  @override
  Future<List<Map<String, Object?>>> changes(
    String table, {
    required SyncCursor? after,
    required int limit,
    String? projectId,
  }) => _guard(() async {
    var query = _client.from(table).select();
    // The user may read their projects' rows too: ask for one or the other.
    query = projectId == null
        ? query.isFilter('project_id', null)
        : query.eq('project_id', projectId);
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
  Future<Set<String>> ownIds(String userId, String table, Set<String> ids) =>
      _guard(() async {
        final found = <String>{};
        // Ids travel in the URL: keep it short.
        final all = ids.toList();
        for (var i = 0; i < all.length; i += 100) {
          // RLS answers for the session: an account switched meanwhile would
          // make every row look foreign.
          if (_client.auth.currentUser?.id != userId) {
            throw const SyncException(SyncFailure.auth, 'account changed');
          }
          final rows = await _client
              .from(table)
              .select('id')
              .eq('user_id', userId)
              .inFilter('id', all.skip(i).take(100).toList());
          found.addAll([for (final r in rows) r['id']! as String]);
        }
        return found;
      });

  @override
  Future<List<String>> projectMembers(String projectId) => _guard(() async {
    final rows = await _client
        .from('project_members')
        .select('user_id')
        .eq('project_id', projectId);
    return [for (final r in rows) r['user_id']! as String];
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

  /// Supabase Realtime (`supabase_realtime` publication, RLS applies): one
  /// channel per listener, removed when the listener cancels. Connection
  /// errors are only logged; periodic sync still covers them.
  @override
  Stream<void> remoteChanges(
    String userId,
    List<String> tables, {
    String? projectId,
  }) {
    RealtimeChannel? channel;
    late final StreamController<void> out;
    out = StreamController<void>(
      onListen: () {
        // A topic of its own: joining one twice closes the first channel.
        var c = _client.channel(
          projectId == null ? 'sync:$userId' : 'project:$projectId',
        );
        for (final table in tables) {
          c = c.onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: table,
            filter: PostgresChangeFilter(
              type: PostgresChangeFilterType.eq,
              column: projectId == null ? 'user_id' : 'project_id',
              value: projectId ?? userId,
            ),
            callback: (_) {
              if (!out.isClosed) out.add(null);
            },
          );
        }
        channel = c.subscribe((status, error) {
          if (error != null) debugPrint('Sync: live updates $status: $error');
        });
      },
      onCancel: () async {
        final c = channel;
        channel = null;
        if (c != null) await _client.removeChannel(c);
      },
    );
    return out.stream;
  }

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
      throw SyncException(switch (e.code) {
        'PGRST301' || '401' || '42501' => SyncFailure.auth,
        quotaErrorCode => SyncFailure.quota,
        _ => SyncFailure.server,
      }, '${e.code}: ${e.message}');
    } on StorageException catch (e) {
      throw SyncException(switch (e.statusCode) {
        // The insert policy also caps the number of images per account.
        '403' when e.message.contains('row-level security') =>
          SyncFailure.quota,
        '401' || '403' => SyncFailure.auth,
        _ => SyncFailure.server,
      }, '${e.statusCode}: ${e.message}');
    } on Exception catch (e) {
      // Socket / HTTP client errors: offline or unreachable.
      throw SyncException(SyncFailure.network, '$e');
    }
  }
}
