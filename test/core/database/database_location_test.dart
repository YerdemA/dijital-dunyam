import 'dart:io';

import 'package:dijital_dunyam/core/database/database_location_io.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late String legacyDir;
  late String targetDir;
  const name = 'db';

  setUp(() async {
    root = await Directory.systemTemp.createTemp('db_location_test');
    legacyDir = p.join(root.path, 'Documents');
    targetDir = p.join(root.path, 'Support', 'app');
    await Directory(legacyDir).create(recursive: true);
  });

  tearDown(() => root.delete(recursive: true));

  File legacyFile([String suffix = '']) =>
      File(p.join(legacyDir, '$name.sqlite$suffix'));
  File targetFile([String suffix = '']) =>
      File(p.join(targetDir, '$name.sqlite$suffix'));

  Future<String> relocate() => relocateLegacyDatabase(
    name: name,
    targetDir: targetDir,
    legacyDir: legacyDir,
  );

  test(
    'fresh install: target path, directory created, nothing moved',
    () async {
      final path = await relocate();
      expect(path, targetFile().path);
      expect(Directory(targetDir).existsSync(), isTrue);
      expect(targetFile().existsSync(), isFalse);
    },
  );

  test('moves the legacy database with its side files', () async {
    await legacyFile().writeAsString('main');
    await legacyFile('-wal').writeAsString('wal');
    await legacyFile('-shm').writeAsString('shm');

    final path = await relocate();

    expect(path, targetFile().path);
    expect(await targetFile().readAsString(), 'main');
    expect(await targetFile('-wal').readAsString(), 'wal');
    expect(await targetFile('-shm').readAsString(), 'shm');
    expect(legacyFile().existsSync(), isFalse);
    expect(legacyFile('-wal').existsSync(), isFalse);
    expect(legacyFile('-shm').existsSync(), isFalse);
  });

  test('an existing target wins; the legacy file is left alone', () async {
    await Directory(targetDir).create(recursive: true);
    await targetFile().writeAsString('new');
    await legacyFile().writeAsString('old');

    expect(await relocate(), targetFile().path);
    expect(await targetFile().readAsString(), 'new');
    expect(await legacyFile().readAsString(), 'old');
  });

  test('second start after a move is a no-op', () async {
    await legacyFile().writeAsString('main');
    await relocate();
    expect(await relocate(), targetFile().path);
    expect(await targetFile().readAsString(), 'main');
  });

  test('same directory (e.g. a platform where both resolve equal)', () async {
    await legacyFile().writeAsString('main');
    final path = await relocateLegacyDatabase(
      name: name,
      targetDir: legacyDir,
      legacyDir: legacyDir,
    );
    expect(path, legacyFile().path);
    expect(await legacyFile().readAsString(), 'main');
  });

  test(
    'if the target directory cannot be used, the legacy path is kept',
    () async {
      await legacyFile().writeAsString('main');
      // A *file* where the target directory should be makes create() fail.
      await File(targetDir).create(recursive: true);

      final path = await relocate();

      expect(path, legacyFile().path);
      expect(await legacyFile().readAsString(), 'main');
    },
  );
}
