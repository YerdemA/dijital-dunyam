import 'dart:typed_data';

import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:file_selector/file_selector.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:share_plus/share_plus.dart';

part 'file_exporter.g.dart';

/// What became of an exported file.
enum FileExportResult {
  /// Handed to the share sheet (Android/iOS).
  shared,

  /// Written to a file the user picked (desktop).
  saved,

  /// The user closed the share sheet / save dialog.
  cancelled,
}

/// The kind of file being exported: its MIME type and extension.
class ExportFileType {
  const new({
    required this.label,
    required this.mimeType,
    required this.extension,
  });

  static const ExportFileType png = ExportFileType(
    label: 'PNG',
    mimeType: 'image/png',
    extension: 'png',
  );

  static const ExportFileType pdf = ExportFileType(
    label: 'PDF',
    mimeType: 'application/pdf',
    extension: 'pdf',
  );

  static const ExportFileType svg = ExportFileType(
    label: 'SVG',
    mimeType: 'image/svg+xml',
    extension: 'svg',
  );

  static const ExportFileType json = ExportFileType(
    label: 'JSON',
    mimeType: 'application/json',
    extension: 'json',
  );

  static const ExportFileType markdown = ExportFileType(
    label: 'Markdown',
    mimeType: 'text/markdown',
    extension: 'md',
  );

  static const ExportFileType ics = ExportFileType(
    label: 'iCalendar',
    mimeType: 'text/calendar',
    extension: 'ics',
  );

  /// [name] made safe as a file name (Windows rules), with the extension.
  String fileName(String name) {
    final safe = name
        .replaceAll(RegExp(r'[\\/:*?"<>|\x00-\x1F]'), '-')
        .trim()
        .replaceAll(RegExp(r'[. ]+$'), '');
    return '${safe.isEmpty ? '-' : safe}.$extension';
  }

  /// File type name shown in the desktop save dialog filter.
  final String label;
  final String mimeType;

  /// Without the dot.
  final String extension;
}

/// Hands a file to the user: the share sheet on phones, a "save as" dialog on
/// desktop (CLAUDE.md: platform differences behind one interface).
abstract interface class FileExporter {
  /// Whether [export] saves a file (desktop) rather than sharing.
  bool get savesToFile;

  Future<FileExportResult> export(
    Uint8List bytes, {
    required String fileName,
    required ExportFileType type,
    required String dialogTitle,
  });
}

/// [FileExporter] with share_plus (mobile) and file_selector (desktop).
// TODO(ios): pass sharePositionOrigin for the iPad share popover.
// TODO(macos): verify the save dialog with the sandbox entitlements.
class PlatformFileExporter implements FileExporter {
  const new();

  @override
  bool get savesToFile => AppPlatform.isDesktop;

  @override
  Future<FileExportResult> export(
    Uint8List bytes, {
    required String fileName,
    required ExportFileType type,
    required String dialogTitle,
  }) async {
    final file = XFile.fromData(bytes, mimeType: type.mimeType, name: fileName);
    if (savesToFile) {
      final location = await getSaveLocation(
        suggestedName: fileName,
        acceptedTypeGroups: [
          XTypeGroup(
            label: type.label,
            extensions: [type.extension],
            mimeTypes: [type.mimeType],
          ),
        ],
      );
      if (location == null) return FileExportResult.cancelled;
      var path = location.path;
      final suffix = '.${type.extension}';
      if (!path.toLowerCase().endsWith(suffix)) path = '$path$suffix';
      await file.saveTo(path);
      return FileExportResult.saved;
    }
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [file],
        fileNameOverrides: [fileName],
        title: dialogTitle,
      ),
    );
    return result.status == ShareResultStatus.dismissed
        ? FileExportResult.cancelled
        : FileExportResult.shared;
  }
}

@Riverpod(keepAlive: true)
FileExporter fileExporter(Ref ref) => const PlatformFileExporter();
