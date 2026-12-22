import 'package:flutter/foundation.dart';

/// What a participant may do in a shared project.
enum ProjectRole {
  owner,
  editor,
  reader;

  /// The stored / cloud name; anything unknown may only read.
  static ProjectRole parse(String name) => values.asNameMap()[name] ?? reader;

  bool get canEdit => this != reader;
}

/// A project the signed-in user (e-mail account or anonymous) takes part in.
typedef ProjectAccess = ({String id, String name, ProjectRole role});

/// The codes others join with.
typedef ProjectCodes = ({String reader, String editor});

enum ProjectFailure {
  /// No project has this code (mistyped, or it was renewed).
  invalidCode,

  /// Offline or the server is unreachable.
  network,

  /// This build has no cloud.
  unavailable,

  /// The server refused or failed.
  server,
}

@immutable
class ProjectException implements Exception {
  const new(this.failure, [this.message = '']);

  final ProjectFailure failure;
  final String message;

  @override
  String toString() => 'ProjectException($failure, $message)';
}

enum ProjectAction { created, updated, deleted }

/// One line of a project's change log.
@immutable
class ProjectChange {
  const new({
    required this.actor,
    required this.action,
    required this.component,
    required this.label,
    required this.fields,
    required this.at,
  });

  /// The participant's chosen name; may be empty.
  final String actor;
  final ProjectAction action;

  /// Table of the changed record (`notes`, `grid_cells`, ...).
  final String component;

  /// Title or name of the record; empty for rows without one.
  final String label;

  /// Changed columns (updates only).
  final List<String> fields;
  final DateTime at;
}

/// Shared projects on the server. Calls throw [ProjectException].
abstract interface class ProjectCloud {
  Future<ProjectAccess> create({
    required String id,
    required String name,
    required String displayName,
    required String readCode,
    required String editCode,
  });

  Future<ProjectAccess> join({
    required String code,
    required String displayName,
  });

  /// Projects of the current session; empty without one (looking at the list
  /// must not create an anonymous user).
  Future<List<ProjectAccess>> memberships();

  Future<List<ProjectChange>> activity(String projectId);

  /// Replaces the code of [role] (reader or editor).
  Future<void> setCode({
    required String projectId,
    required ProjectRole role,
    required String code,
  });
}
