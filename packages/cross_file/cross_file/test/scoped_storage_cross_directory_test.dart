// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cross_file/cross_file.dart';
import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_stubs.dart';

void main() {
  group('XDirectory', () {
    test('exists', () async {
      const exists = true;
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXDirectory:
            (PlatformScopedStorageXDirectoryCreationParams params) =>
                TestScopedStorageXDirectory(params, onExists: () async => exists),
      );

      final directory = ScopedStorageXDirectory(uri: 'uri');

      expect(await directory.exists(), exists);
    });

    test('list', () async {
      final entities = <PlatformXEntity>[
        TestScopedStorageXFile(const PlatformScopedStorageXFileCreationParams(uri: 'uri1')),
        TestScopedStorageXDirectory(
          const PlatformScopedStorageXDirectoryCreationParams(uri: 'uri2'),
        ),
        TestXEntity(const PlatformXFileCreationParams(uri: 'uri3')),
      ];
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXDirectory:
            (PlatformScopedStorageXDirectoryCreationParams params) => TestScopedStorageXDirectory(
              params,
              onList: (PlatformListParams params) => Stream.fromIterable(entities),
            ),
      );

      final directory = ScopedStorageXDirectory(uri: 'uri');

      final List<XEntity> directoryEntities = await directory.list().toList();
      expect(directoryEntities.length, entities.length);
      expect(directoryEntities.first, isA<ScopedStorageXFile>());
      expect(directoryEntities.first.uri, entities.first.params.uri);
      expect(directoryEntities[1], isA<ScopedStorageXDirectory>());
      expect(directoryEntities[1].uri, entities[1].params.uri);
      expect(directoryEntities[2], isA<XEntity>());
      expect(directoryEntities[2].uri, entities[2].params.uri);
    });

    test('canRead', () async {
      const canRead = false;
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXDirectory:
            (PlatformScopedStorageXDirectoryCreationParams params) =>
                TestScopedStorageXDirectory(params, onCanRead: () async => canRead),
      );

      final file = ScopedStorageXDirectory(uri: 'uri');

      expect(await file.canRead(), canRead);
    });

    test('canWrite', () async {
      const canWrite = false;
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXDirectory:
            (PlatformScopedStorageXDirectoryCreationParams params) =>
                TestScopedStorageXDirectory(params, onCanWrite: () async => canWrite),
      );

      final file = ScopedStorageXDirectory(uri: 'uri');

      expect(await file.canWrite(), canWrite);
    });

    test('dispose', () async {
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXDirectory:
            (PlatformScopedStorageXDirectoryCreationParams params) =>
                TestScopedStorageXDirectory(params, onDispose: expectAsync0(() async {})),
      );

      final directory = ScopedStorageXDirectory(uri: 'uri');
      await expectLater(directory.dispose(), completes);
    });

    group('calling methods after dispose', () {
      setUp(() async {
        CrossFilePlatform.instance = TestCrossFilePlatform(
          onCreatePlatformScopedStorageXDirectory:
              (PlatformScopedStorageXDirectoryCreationParams params) =>
                  TestScopedStorageXDirectory(params),
        );
      });

      test('list does not throw', () async {
        final directory = ScopedStorageXDirectory(uri: 'my/dir/');
        await directory.dispose();
        expect(() => directory.list(), returnsNormally);
      });

      test('listening to list stream after dispose throws AssertionError', () async {
        final directory = ScopedStorageXDirectory(uri: 'my/dir/');
        final Stream<XEntity> stream = directory.list();
        await directory.dispose();
        await expectLater(stream.drain<void>(), throwsAssertionError);
      });

      test('canRead throws AssertionError', () async {
        final directory = ScopedStorageXDirectory(uri: 'my/dir/');
        await directory.dispose();
        await expectLater(() => directory.canRead(), throwsAssertionError);
      });

      test('createFile throws AssertionError', () async {
        final directory = ScopedStorageXDirectory(uri: 'my/dir/');
        await directory.dispose();
        await expectLater(directory.createFile('name'), throwsAssertionError);
      });

      test('createDirectory throws AssertionError', () async {
        final directory = ScopedStorageXDirectory(uri: 'my/dir/');
        await directory.dispose();
        await expectLater(directory.createDirectory('name'), throwsAssertionError);
      });

      test('canWrite throws AssertionError', () async {
        final directory = ScopedStorageXDirectory(uri: 'my/dir/');
        await directory.dispose();
        await expectLater(directory.canWrite(), throwsAssertionError);
      });

      test('delete throws AssertionError', () async {
        final directory = ScopedStorageXDirectory(uri: 'my/dir/');
        await directory.dispose();
        await expectLater(directory.delete(), throwsAssertionError);
      });
    });

    test('createFile', () async {
      const fileName = 'new_file.txt';
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXDirectory:
            (PlatformScopedStorageXDirectoryCreationParams params) => TestScopedStorageXDirectory(
              params,
              onCreateFile: expectAsync1((PlatformCreateFileParams createParams) async {
                expect(createParams.name, fileName);
                return TestScopedStorageXFile(
                  const PlatformScopedStorageXFileCreationParams(uri: fileName),
                );
              }),
            ),
      );

      final directory = ScopedStorageXDirectory(uri: 'uri');
      final XFile file = await directory.createFile(fileName);

      expect(file, isA<ScopedStorageXFile>());
      expect(file.uri, fileName);
    });

    test('createFile rejects invalid file names', () async {
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXDirectory:
            (PlatformScopedStorageXDirectoryCreationParams params) => TestScopedStorageXDirectory(
              params,
              onCreateFile: (PlatformCreateFileParams createParams) async {
                return TestScopedStorageXFile(
                  const PlatformScopedStorageXFileCreationParams(uri: 'file.txt'),
                );
              },
            ),
      );
      addTearDown(() => CrossFilePlatform.instance = null);

      final directory = XDirectory.scopedStorage(uri: 'my/dir/');
      await expectLater(directory.createFile(''), throwsArgumentError);
      await expectLater(directory.createFile('..'), throwsArgumentError);
      await expectLater(directory.createFile('.'), throwsArgumentError);
      await expectLater(directory.createFile('a/myFile.txt'), throwsArgumentError);
      await expectLater(directory.createFile('../myFile.txt'), throwsArgumentError);
      await expectLater(directory.createFile('./myFile.txt'), throwsArgumentError);
      await expectLater(directory.createFile('/myFile.txt'), throwsArgumentError);
      await expectLater(directory.createFile('/myFile.txt'), throwsArgumentError);
      await expectLater(directory.createFile(r'..\myFile.txt'), throwsArgumentError);
      await expectLater(directory.createFile(r'.\myFile.txt'), throwsArgumentError);
      await expectLater(directory.createFile('a/myFile.txt'), throwsArgumentError);
      await expectLater(directory.createFile(r'\myFile.txt'), throwsArgumentError);
      await expectLater(directory.createFile(r'\\myFile.txt'), throwsArgumentError);
    });

    test('createDirectory', () async {
      const dirName = 'sub_dir';
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXDirectory:
            (PlatformScopedStorageXDirectoryCreationParams params) => TestScopedStorageXDirectory(
              params,
              onCreateDirectory: expectAsync1((PlatformCreateDirectoryParams createParams) async {
                expect(createParams.name, dirName);
                return TestScopedStorageXDirectory(
                  const PlatformScopedStorageXDirectoryCreationParams(uri: dirName),
                );
              }),
            ),
      );

      final directory = ScopedStorageXDirectory(uri: 'uri');
      final XDirectory subDir = await directory.createDirectory(dirName);

      expect(subDir, isA<ScopedStorageXDirectory>());
      expect(subDir.uri, dirName);
    });

    test('createDirectory rejects invalid directory names', () async {
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXDirectory:
            (PlatformScopedStorageXDirectoryCreationParams params) => TestScopedStorageXDirectory(
              params,
              onCreateDirectory: (PlatformCreateDirectoryParams createParams) async {
                return TestScopedStorageXDirectory(
                  const PlatformScopedStorageXDirectoryCreationParams(uri: 'dir/'),
                );
              },
            ),
      );

      final directory = XDirectory.scopedStorage(uri: 'my/dir/');
      await expectLater(directory.createDirectory(''), throwsArgumentError);
      await expectLater(directory.createDirectory('..'), throwsArgumentError);
      await expectLater(directory.createDirectory('.'), throwsArgumentError);
      await expectLater(directory.createDirectory('a/myDir'), throwsArgumentError);
      await expectLater(directory.createDirectory('../myDir'), throwsArgumentError);
      await expectLater(directory.createDirectory('./myDir'), throwsArgumentError);
      await expectLater(directory.createDirectory('/myDir'), throwsArgumentError);
      await expectLater(directory.createDirectory(r'..\myDir'), throwsArgumentError);
      await expectLater(directory.createDirectory(r'.\myDir'), throwsArgumentError);
      await expectLater(directory.createDirectory(r'a\myDir'), throwsArgumentError);
      await expectLater(directory.createDirectory(r'\myDir'), throwsArgumentError);
      await expectLater(directory.createDirectory(r'\\myDir'), throwsArgumentError);
    });

    test('delete', () async {
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXDirectory:
            (PlatformScopedStorageXDirectoryCreationParams params) => TestScopedStorageXDirectory(
              params,
              onDelete: expectAsync1((PlatformDirectoryDeleteParams deleteParams) async {}),
            ),
      );

      final directory = ScopedStorageXDirectory(uri: 'uri');

      await expectLater(directory.delete(), completes);
    });
  });
}
