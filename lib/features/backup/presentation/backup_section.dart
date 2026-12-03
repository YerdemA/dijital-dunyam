import 'dart:typed_data';

import 'package:clock/clock.dart';
import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/sharing/file_exporter.dart';
import 'package:dijital_dunyam/core/sharing/file_importer.dart';
import 'package:dijital_dunyam/features/backup/data/backup_providers.dart';
import 'package:dijital_dunyam/features/backup/domain/backup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

/// Settings: export a backup file and restore (merge) one.
class BackupSection extends ConsumerStatefulWidget {
  const new({super.key});

  static const ValueKey<String> exportKey = ValueKey('backupExport');
  static const ValueKey<String> importKey = ValueKey('backupImport');

  /// `dijital-dunyam-yedek-2026-12-03.json` (local date).
  static String fileName(AppLocalizations l10n, DateTime now) =>
      '${l10n.backupFileName(DateFormat('yyyy-MM-dd').format(now))}'
      '.${ExportFileType.json.extension}';

  @override
  ConsumerState<BackupSection> createState() => _BackupSectionState();
}

class _BackupSectionState extends ConsumerState<BackupSection> {
  bool _busy = false;

  /// An export or import is under way (picker and dialog included).
  bool _active = false;

  Future<void> _once(Future<void> Function() action) async {
    if (_active) return;
    _active = true;
    try {
      await action();
    } finally {
      _active = false;
    }
  }

  /// Shows progress while [work] runs (not while a picker or dialog is
  /// open).
  Future<T> _working<T>(Future<T> Function() work) async {
    setState(() => _busy = true);
    try {
      return await work();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    try {
      final bytes = await _working(ref.read(backupRepositoryProvider).export);
      final result = await ref
          .read(fileExporterProvider)
          .export(
            bytes,
            fileName: BackupSection.fileName(l10n, clock.now()),
            type: ExportFileType.json,
            dialogTitle: l10n.backupShareTitle,
          );
      if (result == FileExportResult.saved) {
        messenger.showSnackBar(SnackBar(content: Text(l10n.backupSaved)));
      }
    } on Object catch (e, s) {
      debugPrint('Backup export failed: $e\n$s');
      messenger.showSnackBar(SnackBar(content: Text(l10n.backupExportFailed)));
    }
  }

  Future<void> _import() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    void say(String text) =>
        messenger.showSnackBar(SnackBar(content: Text(text)));

    final repository = ref.read(backupRepositoryProvider);
    final Uint8List? bytes;
    final BackupFile backup;
    try {
      bytes = await ref
          .read(fileImporterProvider)
          .pick(type: ExportFileType.json);
      if (bytes == null) return;
      backup = await _working(() async => repository.read(bytes!));
    } on BackupFormatException catch (e) {
      debugPrint('Backup rejected: $e');
      say(
        e.error == BackupError.newerVersion
            ? l10n.backupNewer
            : l10n.backupInvalid,
      );
      return;
    } on Object catch (e, s) {
      debugPrint('Backup read failed: $e\n$s');
      say(l10n.backupRestoreFailed);
      return;
    }

    if (!mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(l10n.backupRestoreTitle),
        content: Text(
          l10n.backupRestoreBody(backup.exportedAt.toLocal(), backup.itemCount),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.backupRestoreAction),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      final result = await _working(() => repository.restore(backup));
      say(
        result.changedNothing
            ? l10n.backupNothingNew
            : l10n.backupRestored(result.added, result.updated),
      );
    } on Object catch (e, s) {
      debugPrint('Backup restore failed: $e\n$s');
      say(l10n.backupRestoreFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ListTile(
          key: BackupSection.exportKey,
          enabled: !_busy,
          leading: const Icon(Icons.upload_file_outlined),
          title: Text(l10n.backupExportTitle),
          subtitle: Text(l10n.backupExportSubtitle),
          onTap: () => _once(_export),
        ),
        ListTile(
          key: BackupSection.importKey,
          enabled: !_busy,
          leading: const Icon(Icons.settings_backup_restore_outlined),
          title: Text(l10n.backupImportTitle),
          subtitle: Text(l10n.backupImportSubtitle),
          onTap: () => _once(_import),
        ),
        if (_busy) const LinearProgressIndicator(),
      ],
    );
  }
}
