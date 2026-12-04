import 'package:dijital_dunyam/core/l10n/l10n.dart';
import 'package:dijital_dunyam/core/sharing/file_exporter.dart';
import 'package:dijital_dunyam/core/sharing/file_importer.dart';
import 'package:dijital_dunyam/features/calendar/data/calendar_providers.dart';
import 'package:dijital_dunyam/features/calendar/data/ics_codec.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Settings > Takvim: export every event as an `.ics` file and import one
/// (from Google Calendar, Outlook...).
class CalendarTransferTiles extends ConsumerStatefulWidget {
  const new({super.key});

  static const ValueKey<String> exportKey = ValueKey('ics.export');
  static const ValueKey<String> importKey = ValueKey('ics.import');

  @override
  ConsumerState<CalendarTransferTiles> createState() =>
      _CalendarTransferTilesState();
}

class _CalendarTransferTilesState extends ConsumerState<CalendarTransferTiles> {
  bool _busy = false;

  Future<void> _run(Future<void> Function() work) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await work();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _export() => _run(() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    void say(String text) =>
        messenger.showSnackBar(SnackBar(content: Text(text)));
    try {
      final exported = await ref.read(calendarTransferProvider).export();
      if (exported.count == 0) {
        say(l10n.icsExportEmpty);
        return;
      }
      final result = await ref
          .read(fileExporterProvider)
          .export(
            exported.bytes,
            fileName: ExportFileType.ics.fileName(l10n.icsFileName),
            type: ExportFileType.ics,
            dialogTitle: l10n.icsFileName,
          );
      if (result == FileExportResult.saved) say(l10n.icsSaved(exported.count));
    } on Object catch (e, s) {
      debugPrint('Calendar export failed: $e\n$s');
      say(l10n.icsExportFailed);
    }
  });

  Future<void> _import() => _run(() async {
    final l10n = context.l10n;
    final messenger = ScaffoldMessenger.of(context);
    void say(String text) =>
        messenger.showSnackBar(SnackBar(content: Text(text)));
    try {
      final bytes = await ref
          .read(fileImporterProvider)
          .pick(type: ExportFileType.ics);
      if (bytes == null) return;
      final result = await ref.read(calendarTransferProvider).import(bytes);
      final skipped = result.duplicates + result.skipped;
      say(
        skipped == 0
            ? l10n.icsImported(result.added)
            : l10n.icsImportedSkipped(result.added, skipped),
      );
    } on IcsFormatException catch (e) {
      debugPrint('Calendar import rejected: $e');
      say(l10n.icsInvalid);
    } on Object catch (e, s) {
      debugPrint('Calendar import failed: $e\n$s');
      say(l10n.icsImportFailed);
    }
  });

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    return Column(
      children: [
        ListTile(
          key: CalendarTransferTiles.exportKey,
          enabled: !_busy,
          leading: const Icon(Icons.ios_share_outlined),
          title: Text(l10n.icsExport),
          subtitle: Text(l10n.icsExportSubtitle),
          onTap: _export,
        ),
        ListTile(
          key: CalendarTransferTiles.importKey,
          enabled: !_busy,
          leading: const Icon(Icons.file_open_outlined),
          title: Text(l10n.icsImport),
          subtitle: Text(l10n.icsImportSubtitle),
          onTap: _import,
        ),
      ],
    );
  }
}
