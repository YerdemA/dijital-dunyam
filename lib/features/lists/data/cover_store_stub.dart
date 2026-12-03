import 'dart:typed_data';

import 'package:dijital_dunyam/features/lists/data/cover_store.dart';
import 'package:flutter/widgets.dart';

/// Platforms without a file system (web): no covers, initials are shown.
CoverStore createCoverStore() => const _NoCoverStore();

class _NoCoverStore implements CoverStore {
  const new();

  @override
  Future<void> init() async {}

  @override
  Future<String?> pickAndStore() async => null;

  @override
  Future<void> delete(String fileName) async {}

  @override
  ImageProvider? image(String fileName) => null;

  @override
  Future<Uint8List?> read(String fileName) async => null;

  @override
  Future<Map<String, DateTime>> list() async => const {};

  @override
  Future<void> write(String fileName, Uint8List bytes) async {}
}
