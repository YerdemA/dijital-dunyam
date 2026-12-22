import 'dart:math';

import 'package:dijital_dunyam/core/database/app_database.dart';
import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/features/projects/domain/project_cloud.dart';
import 'package:drift/drift.dart';

/// Shared projects this device knows, and which one is open. While a project
/// is open every module shows (and adds to) that project; none = personal.
class ProjectsRepository {
  new(this._db, this._cloud);

  final AppDatabase _db;

  /// `null` without a cloud.
  final ProjectCloud? _cloud;

  /// No look-alikes (0/O, 1/I): codes are also typed by hand.
  static const String _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const int codeLength = 20;

  static String generateCode() {
    final random = Random.secure();
    return [
      for (var i = 0; i < codeLength; i++)
        _alphabet[random.nextInt(_alphabet.length)],
    ].join();
  }

  static ProjectAccess _access(Project row) =>
      (id: row.id, name: row.name, role: ProjectRole.parse(row.role));

  Stream<List<ProjectAccess>> watchProjects() => (_db.select(
    _db.projects,
  )..orderBy([(p) => OrderingTerm.desc(p.createdAt)])).map(_access).watch();

  Stream<ProjectAccess?> watchProject(String id) => (_db.select(
    _db.projects,
  )..where((p) => p.id.equals(id))).map(_access).watchSingleOrNull();

  Future<ProjectAccess?> getProject(String id) => (_db.select(
    _db.projects,
  )..where((p) => p.id.equals(id))).map(_access).getSingleOrNull();

  // The open project ---------------------------------------------------------

  /// The open project; `null` = the personal space.
  Stream<ProjectAccess?> watchActiveProject() {
    final query = _db.select(_db.projects).join([
      innerJoin(
        _db.appSettings,
        _db.appSettings.value.equalsExp(_db.projects.id) &
            _db.appSettings.name.equals(AppDatabase.activeProjectSetting),
        useColumns: false,
      ),
    ]);
    return query
        .map((r) => _access(r.readTable(_db.projects)))
        .watchSingleOrNull();
  }

  Future<void> setActiveProject(String? id) async {
    if (id == null) {
      await (_db.delete(
        _db.appSettings,
      )..where((s) => s.name.equals(AppDatabase.activeProjectSetting))).go();
      return;
    }
    await _db
        .into(_db.appSettings)
        .insertOnConflictUpdate(
          AppSettingsCompanion.insert(
            name: AppDatabase.activeProjectSetting,
            value: id,
          ),
        );
  }

  // Membership ---------------------------------------------------------------

  /// Creates a project; its codes are kept on this device ([watchCodes]).
  Future<ProjectAccess> create({
    required String name,
    required String displayName,
  }) async {
    final readCode = generateCode();
    final editCode = generateCode();
    final access = await _requireCloud().create(
      id: newId(),
      name: name.trim(),
      displayName: displayName.trim(),
      readCode: readCode,
      editCode: editCode,
    );
    await _db.transaction(() async {
      await _save(access);
      await _saveCodes(access.id, readCode: readCode, editCode: editCode);
    });
    return access;
  }

  Future<ProjectAccess> join({
    required String code,
    required String displayName,
  }) async {
    final access = await _requireCloud().join(
      code: code,
      displayName: displayName.trim(),
    );
    await _db.transaction(() => _save(access));
    return access;
  }

  /// Brings names, roles and projects joined on the account's other devices
  /// here. Projects the current session does not know stay listed: they may
  /// belong to a signed-out account.
  Future<void> refresh() async {
    final cloud = _cloud;
    if (cloud == null) return;
    final memberships = await cloud.memberships();
    await _db.transaction(() async {
      for (final access in memberships) {
        await _save(access);
      }
    });
  }

  Future<void> _save(ProjectAccess access) async {
    final existing = await getProject(access.id);
    if (existing == null) {
      await _db
          .into(_db.projects)
          .insert(
            ProjectsCompanion.insert(
              id: access.id,
              name: access.name,
              role: Value(access.role.name),
              createdAt: nowUtc(),
            ),
          );
      return;
    }
    if (existing != access) {
      await (_db.update(
        _db.projects,
      )..where((p) => p.id.equals(access.id))).write(
        ProjectsCompanion(
          name: Value(access.name),
          role: Value(access.role.name),
        ),
      );
    }
  }

  // Codes --------------------------------------------------------------------

  /// The project's codes, on the device that made them; `null` elsewhere
  /// (the server only keeps hashes).
  Stream<ProjectCodes?> watchCodes(String projectId) =>
      (_db.select(_db.projectSecrets)
            ..where((s) => s.projectId.equals(projectId)))
          .map((s) => (reader: s.readCode, editor: s.editCode))
          .watchSingleOrNull();

  /// Replaces the code of [role]; participants keep their access.
  Future<String> renewCode(String projectId, ProjectRole role) async {
    final code = generateCode();
    await _requireCloud().setCode(projectId: projectId, role: role, code: code);
    await (_db.update(
      _db.projectSecrets,
    )..where((s) => s.projectId.equals(projectId))).write(
      role == ProjectRole.reader
          ? ProjectSecretsCompanion(readCode: Value(code))
          : ProjectSecretsCompanion(editCode: Value(code)),
    );
    return code;
  }

  /// New codes for an owner whose device does not have them.
  Future<void> renewAllCodes(String projectId) async {
    final cloud = _requireCloud();
    final readCode = generateCode();
    final editCode = generateCode();
    await cloud.setCode(
      projectId: projectId,
      role: ProjectRole.reader,
      code: readCode,
    );
    await cloud.setCode(
      projectId: projectId,
      role: ProjectRole.editor,
      code: editCode,
    );
    await _saveCodes(projectId, readCode: readCode, editCode: editCode);
  }

  Future<void> _saveCodes(
    String projectId, {
    required String readCode,
    required String editCode,
  }) => _db
      .into(_db.projectSecrets)
      .insertOnConflictUpdate(
        ProjectSecretsCompanion.insert(
          projectId: projectId,
          readCode: readCode,
          editCode: editCode,
        ),
      );

  Future<List<ProjectChange>> activity(String projectId) =>
      _requireCloud().activity(projectId);

  ProjectCloud _requireCloud() =>
      _cloud ?? (throw const ProjectException(ProjectFailure.unavailable));
}
