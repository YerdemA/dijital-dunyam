import 'dart:io';
import 'dart:typed_data';

import 'package:dijital_dunyam/core/database/sync_columns.dart';
import 'package:dijital_dunyam/features/lists/data/cover_store.dart';
import 'package:flutter/widgets.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Covers in `<app support>/covers/`, picked with `image_picker`
/// (Android photo picker, Windows file dialog; iOS/macOS supported too).
CoverStore createCoverStore() => FileCoverStore(
  directory: () async =>
      p.join((await getApplicationSupportDirectory()).path, 'covers'),
  pick: () => ImagePicker().pickImage(
    source: ImageSource.gallery,
    // Covers are small; keeps the app folder light (ignored where the
    // platform cannot resize).
    maxWidth: FileCoverStore.maxWidth,
    maxHeight: FileCoverStore.maxHeight,
    imageQuality: FileCoverStore.quality,
  ),
);

class FileCoverStore implements CoverStore {
  new({required this._directory, required this._pick});

  static const double maxWidth = 900;
  static const double maxHeight = 1350;
  static const int quality = 85;
  static const Set<String> _extensions = {
    '.jpg',
    '.jpeg',
    '.png',
    '.webp',
    '.gif',
    '.bmp',
    '.heic',
  };

  final Future<String> Function() _directory;
  final Future<XFile?> Function() _pick;
  String? _dir;

  Future<String> _ensureDir() async {
    final dir = _dir ??= await _directory();
    await Directory(dir).create(recursive: true);
    return dir;
  }

  @override
  Future<void> init() => _ensureDir();

  @override
  Future<String?> pickAndStore() async {
    final picked = await _pick();
    if (picked == null) return null;
    final dir = await _ensureDir();
    final ext = p.extension(picked.name).toLowerCase();
    final name = '${newId()}${_extensions.contains(ext) ? ext : '.jpg'}';
    await picked.saveTo(p.join(dir, name));
    return name;
  }

  @override
  Future<void> delete(String fileName) async {
    final dir = await _ensureDir();
    final file = File(p.join(dir, p.basename(fileName)));
    try {
      if (file.existsSync()) await file.delete();
    } on FileSystemException catch (e) {
      debugPrint('Could not delete cover $fileName: $e');
    }
  }

  @override
  ImageProvider? image(String fileName) {
    final dir = _dir;
    if (dir == null) return null;
    final file = File(p.join(dir, p.basename(fileName)));
    return file.existsSync() ? FileImage(file) : null;
  }

  @override
  Future<Uint8List?> read(String fileName) async {
    final dir = await _ensureDir();
    final file = File(p.join(dir, p.basename(fileName)));
    try {
      return file.existsSync() ? await file.readAsBytes() : null;
    } on FileSystemException catch (e) {
      debugPrint('Could not read cover $fileName: $e');
      return null;
    }
  }

  @override
  Future<Map<String, DateTime>> list() async {
    final dir = Directory(await _ensureDir());
    return {
      await for (final entity in dir.list())
        if (entity is File)
          p.basename(entity.path): entity.lastModifiedSync().toUtc(),
    };
  }

  @override
  Future<void> write(String fileName, Uint8List bytes) async {
    final dir = await _ensureDir();
    // basename: a name from a backup file must not leave the cover folder.
    final file = File(p.join(dir, p.basename(fileName)));
    if (file.existsSync()) return;
    await file.writeAsBytes(bytes, flush: true);
  }
}
