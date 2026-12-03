import 'dart:typed_data';

import 'package:dijital_dunyam/core/platform/app_platform.dart';
import 'package:dijital_dunyam/core/sharing/file_exporter.dart';
import 'package:file_selector/file_selector.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'file_importer.g.dart';

/// Lets the user pick a file to open (system file picker on every platform).
abstract interface class FileImporter {
  /// The picked file's bytes, or `null` if the user cancelled.
  Future<Uint8List?> pick({required ExportFileType type});
}

/// [FileImporter] with file_selector (Android SAF, Windows open dialog;
/// iOS/macOS supported too).
// TODO(macos): needs the user-selected read entitlement.
class PlatformFileImporter implements FileImporter {
  const new();

  @override
  Future<Uint8List?> pick({required ExportFileType type}) async {
    final file = await openFile(
      acceptedTypeGroups: [
        XTypeGroup(
          label: type.label,
          extensions: [type.extension],
          // Android filters by MIME type only, and file managers often
          // report a downloaded .json as a generic binary.
          mimeTypes: AppPlatform.isAndroid
              ? [type.mimeType, 'application/octet-stream', 'text/plain']
              : [type.mimeType],
        ),
      ],
    );
    if (file == null) return null;
    return await file.readAsBytes();
  }
}

@Riverpod(keepAlive: true)
FileImporter fileImporter(Ref ref) => const PlatformFileImporter();
