import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:dijital_dunyam/features/projects/domain/project_cloud.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// [ProjectCloud] on Supabase (`supabase/migrations/*_projects*.sql`).
/// Taking part needs no e-mail account: without a session an anonymous one
/// is started.
class ProjectCloudService implements ProjectCloud {
  new(this._client);

  final SupabaseClient _client;

  /// SQLSTATE `join_project` raises for an unknown code.
  static const String _invalidCode = '22023';

  Future<void> _ensureSession() async {
    final session = _client.auth.currentSession;
    if (session == null) {
      await _client.auth.signInAnonymously();
    } else if (session.isExpired) {
      // An expired token makes every call fail with 401.
      await _client.auth.refreshSession();
    }
  }

  @override
  Future<ProjectAccess> create({
    required String id,
    required String name,
    required String displayName,
    required String readCode,
    required String editCode,
  }) => _guard(() async {
    await _ensureSession();
    return _access(
      await _client.rpc<List<dynamic>>(
        'create_project',
        params: {
          'p_id': id,
          'p_name': name,
          'p_display_name': displayName,
          'p_read_hash': _hash(readCode),
          'p_edit_hash': _hash(editCode),
        },
      ),
    );
  });

  @override
  Future<ProjectAccess> join({
    required String code,
    required String displayName,
  }) => _guard(() async {
    await _ensureSession();
    return _access(
      await _client.rpc<List<dynamic>>(
        'join_project',
        params: {'p_code': _normalize(code), 'p_display_name': displayName},
      ),
    );
  });

  @override
  Future<List<ProjectAccess>> memberships() => _guard(() async {
    final user = _client.auth.currentUser;
    if (user == null) return const [];
    await _ensureSession();
    final rows = await _client
        .from('project_members')
        .select('role, projects(id, name)')
        .eq('user_id', user.id);
    return [
      for (final row in rows)
        if (row['projects'] case {
          'id': final String id,
          'name': final String name,
        })
          (id: id, name: name, role: ProjectRole.parse(row['role']! as String)),
    ];
  });

  @override
  Future<List<ProjectChange>> activity(String projectId) => _guard(() async {
    await _ensureSession();
    final rows = await _client
        .from('project_activity')
        .select()
        .eq('project_id', projectId)
        .order('id', ascending: false)
        .limit(100);
    return [
      for (final row in rows)
        ProjectChange(
          actor: row['actor_name'] as String? ?? '',
          action:
              ProjectAction.values.asNameMap()[row['action']] ??
              ProjectAction.updated,
          component: row['component']! as String,
          label: row['record_label'] as String? ?? '',
          fields: [
            ...?(row['changed_fields'] as List<dynamic>?)?.whereType<String>(),
          ],
          at: DateTime.parse(row['changed_at']! as String).toUtc(),
        ),
    ];
  });

  @override
  Future<void> setCode({
    required String projectId,
    required ProjectRole role,
    required String code,
  }) => _guard(() async {
    await _ensureSession();
    await _client.rpc<void>(
      'rotate_project_code',
      params: {
        'p_project_id': projectId,
        'p_role': role.name,
        'p_code_hash': _hash(code),
      },
    );
  });

  static ProjectAccess _access(List<dynamic> result) {
    final row = result.single as Map<String, Object?>;
    return (
      id: row['id']! as String,
      name: row['name']! as String,
      role: ProjectRole.parse(row['role']! as String),
    );
  }

  /// Codes survive being pasted with spaces, line breaks or dashes.
  static String _normalize(String code) =>
      code.replaceAll(RegExp(r'[\s-]'), '').toUpperCase();

  static String _hash(String code) =>
      sha256.convert(utf8.encode(_normalize(code))).toString();

  static Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on AuthRetryableFetchException catch (e) {
      throw ProjectException(ProjectFailure.network, e.message);
    } on AuthException catch (e) {
      throw ProjectException(ProjectFailure.server, e.message);
    } on PostgrestException catch (e) {
      throw ProjectException(
        e.code == _invalidCode
            ? ProjectFailure.invalidCode
            : ProjectFailure.server,
        '${e.code}: ${e.message}',
      );
    } on Exception catch (e) {
      // Socket / HTTP client errors: offline or unreachable.
      throw ProjectException(ProjectFailure.network, '$e');
    }
  }
}
