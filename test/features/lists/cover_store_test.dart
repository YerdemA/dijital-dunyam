import 'dart:io';

import 'package:dijital_dunyam/features/lists/data/cover_store_io.dart';
import 'package:dijital_dunyam/features/lists/presentation/widgets/item_cover.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late String coversDir;
  XFile? next;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('cover_store_test');
    coversDir = p.join(root.path, 'support', 'covers');
    next = null;
  });

  tearDown(() => root.delete(recursive: true));

  FileCoverStore store() =>
      FileCoverStore(directory: () async => coversDir, pick: () async => next);

  Future<XFile> source(String name, String content) async {
    final file = File(p.join(root.path, name));
    await file.writeAsString(content);
    return XFile(file.path);
  }

  test('init creates the directory; image is null before it', () async {
    final s = store();
    expect(s.image('x.jpg'), isNull);
    await s.init();
    expect(Directory(coversDir).existsSync(), isTrue);
  });

  test('a picked image is copied under a new name', () async {
    final s = store();
    await s.init();
    next = await source('Photo.PNG', 'png-bytes');

    final name = await s.pickAndStore();

    expect(name, isNotNull);
    expect(p.extension(name!), '.png');
    expect(p.basename(name), name, reason: 'only a file name is stored');
    expect(await File(p.join(coversDir, name)).readAsString(), 'png-bytes');
    expect(File(next!.path).existsSync(), isTrue, reason: 'source is kept');
    expect(s.image(name), isA<FileImage>());
  });

  test('unknown extensions are stored as .jpg', () async {
    final s = store();
    next = await source('photo.unknown', 'x');
    expect(p.extension((await s.pickAndStore())!), '.jpg');
  });

  test('cancelled pick returns null', () async {
    expect(await store().pickAndStore(), isNull);
  });

  test('delete removes the file; missing files are ignored', () async {
    final s = store();
    await s.init();
    next = await source('a.jpg', 'x');
    final name = (await s.pickAndStore())!;

    await s.delete(name);
    expect(File(p.join(coversDir, name)).existsSync(), isFalse);
    expect(s.image(name), isNull);
    await s.delete(name);
  });

  test('paths in a file name cannot escape the directory', () async {
    final s = store();
    await s.init();
    final outside = File(p.join(root.path, 'keep.txt'));
    await outside.writeAsString('x');
    await s.delete(p.join('..', '..', 'keep.txt'));
    expect(outside.existsSync(), isTrue);
  });

  test('initials use Turkish casing', () {
    expect(InitialsCover.initials('ince memed'), 'İM');
    expect(InitialsCover.initials('ışık'), 'I');
    expect(InitialsCover.initials('  '), '?');
    expect(InitialsCover.initials('Kürk Mantolu Madonna'), 'KM');
  });
}
