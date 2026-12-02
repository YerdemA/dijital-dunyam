import 'dart:typed_data';

import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:file_selector/file_selector.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:share_plus/share_plus.dart';

part 'image_exporter.g.dart';

/// What became of an exported image.
enum ImageExportResult {
  /// Handed to the share sheet (Android/iOS).
  shared,

  /// Written to a file the user picked (desktop).
  saved,

  /// The user closed the share sheet / save dialog.
  cancelled,
}

/// Hands a PNG to the user: the share sheet on phones, a "save as" dialog on
/// desktop (CLAUDE.md: platform differences behind one interface).
abstract interface class ImageExporter {
  /// Whether [export] saves a file (desktop) rather than sharing.
  bool get savesToFile;

  Future<ImageExportResult> export(
    Uint8List png, {
    required String fileName,
    required String dialogTitle,
  });
}

/// [ImageExporter] with share_plus (mobile) and file_selector (desktop).
// TODO(ios): pass sharePositionOrigin for the iPad share popover.
// TODO(macos): verify the save dialog with the sandbox entitlements.
class PlatformImageExporter implements ImageExporter {
  const new();

  static const String _mimeType = 'image/png';

  @override
  bool get savesToFile => AppPlatform.isDesktop;

  @override
  Future<ImageExportResult> export(
    Uint8List png, {
    required String fileName,
    required String dialogTitle,
  }) async {
    final file = XFile.fromData(png, mimeType: _mimeType, name: fileName);
    if (savesToFile) {
      final location = await getSaveLocation(
        suggestedName: fileName,
        acceptedTypeGroups: const [
          XTypeGroup(label: 'PNG', extensions: ['png'], mimeTypes: [_mimeType]),
        ],
      );
      if (location == null) return ImageExportResult.cancelled;
      var path = location.path;
      if (!path.toLowerCase().endsWith('.png')) path = '$path.png';
      await file.saveTo(path);
      return ImageExportResult.saved;
    }
    final result = await SharePlus.instance.share(
      ShareParams(
        files: [file],
        fileNameOverrides: [fileName],
        title: dialogTitle,
      ),
    );
    return result.status == ShareResultStatus.dismissed
        ? ImageExportResult.cancelled
        : ImageExportResult.shared;
  }
}

@Riverpod(keepAlive: true)
ImageExporter imageExporter(Ref ref) => const PlatformImageExporter();
