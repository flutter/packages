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
        onCreatePlatformFileSystemXDirectory: (PlatformFileSystemXDirectoryCreationParams params) =>
            TestFileSystemXDirectory(params, onExists: () async => exists),
      );

      final directory = XDirectory.fileSystem(path: 'my/dir/');

      expect(await directory.exists(), exists);
    });

    test('list', () async {
      final entities = <PlatformXEntity>[
        TestFileSystemXFile(PlatformFileSystemXFileCreationParams('to/myFile.txt')),
        TestFileSystemXDirectory(PlatformFileSystemXDirectoryCreationParams('files/')),
        TestXEntity(const PlatformXFileCreationParams(uri: 'uri3')),
      ];
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformFileSystemXDirectory: (PlatformFileSystemXDirectoryCreationParams params) =>
            TestFileSystemXDirectory(
              params,
              onList: (PlatformListParams params) => Stream.fromIterable(entities),
            ),
      );

      final directory = XDirectory.fileSystem(path: 'my/dir/');

      final List<XEntity> directoryEntities = await directory.list().toList();
      expect(directoryEntities.length, entities.length);
      expect(directoryEntities.first, isA<XFile>());
      expect(directoryEntities.first.uri, entities.first.params.uri);
      expect(directoryEntities[1], isA<XDirectory>());
      expect(directoryEntities[1].uri, entities[1].params.uri);
      expect(directoryEntities[2], isA<XEntity>());
      expect(directoryEntities[2].uri, entities[2].params.uri);
    });

    test('createFile', () async {
      const fileName = 'new_file.txt';
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformFileSystemXDirectory: (PlatformFileSystemXDirectoryCreationParams params) =>
            TestFileSystemXDirectory(
              params,
              onCreateFile: expectAsync1((PlatformCreateFileParams createParams) async {
                expect(createParams.name, fileName);
                return TestFileSystemXFile(PlatformFileSystemXFileCreationParams(fileName));
              }),
            ),
      );

      final directory = XDirectory.fileSystem(path: 'my/dir/');
      final XFile file = await directory.createFile(fileName);

      expect(file, isA<FileSystemXFile>());
      expect((file as FileSystemXFile).path, fileName);
    });

    test('createFile rejects invalid file names', () async {
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformFileSystemXDirectory: (PlatformFileSystemXDirectoryCreationParams params) =>
            TestFileSystemXDirectory(
              params,
              onCreateFile: (PlatformCreateFileParams createParams) async {
                return TestFileSystemXFile(PlatformFileSystemXFileCreationParams('file.txt'));
              },
            ),
      );
      addTearDown(() => CrossFilePlatform.instance = null);

      final directory = XDirectory.fileSystem(path: 'my/dir/');
      await expectLater(directory.createFile(''), throwsArgumentError);
      await expectLater(directory.createFile('..'), throwsArgumentError);
      await expectLater(directory.createFile('.'), throwsArgumentError);
      await expectLater(directory.createFile('a/myFile.txt'), throwsArgumentError);
      await expectLater(directory.createFile('../myFile.txt'), throwsArgumentError);
      await expectLater(directory.createFile('./myFile.txt'), throwsArgumentError);
      await expectLater(directory.createFile('/myFile.txt'), throwsArgumentError);
      await expectLater(directory.createFile(r'..\myFile.txt'), throwsArgumentError);
      await expectLater(directory.createFile(r'.\myFile.txt'), throwsArgumentError);
      await expectLater(directory.createFile(r'a\myFile.txt'), throwsArgumentError);
      await expectLater(directory.createFile(r'\myFile.txt'), throwsArgumentError);
      await expectLater(directory.createFile(r'\\myFile.txt'), throwsArgumentError);
    });

    test('createDirectory', () async {
      const dirName = 'sub_dir';
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformFileSystemXDirectory: (PlatformFileSystemXDirectoryCreationParams params) =>
            TestFileSystemXDirectory(
              params,
              onCreateDirectory: expectAsync1((PlatformCreateDirectoryParams createParams) async {
                expect(createParams.name, dirName);
                return TestFileSystemXDirectory(
                  PlatformFileSystemXDirectoryCreationParams(dirName),
                );
              }),
            ),
      );

      final directory = XDirectory.fileSystem(path: 'my/dir/');
      final XDirectory subDir = await directory.createDirectory(dirName);

      expect(subDir, isA<FileSystemXDirectory>());
      expect((subDir as FileSystemXDirectory).path, dirName);
    });

    test('createDirectory rejects invalid directory names', () async {
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformFileSystemXDirectory: (PlatformFileSystemXDirectoryCreationParams params) =>
            TestFileSystemXDirectory(
              params,
              onCreateDirectory: (PlatformCreateDirectoryParams createParams) async {
                return TestFileSystemXDirectory(PlatformFileSystemXDirectoryCreationParams('dir/'));
              },
            ),
      );

      final directory = XDirectory.fileSystem(path: 'my/dir/');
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
        onCreatePlatformFileSystemXDirectory: (PlatformFileSystemXDirectoryCreationParams params) =>
            TestFileSystemXDirectory(
              params,
              onDelete: expectAsync1((PlatformDirectoryDeleteParams deleteParams) async {}),
            ),
      );
      addTearDown(() => CrossFilePlatform.instance = null);

      final directory = XDirectory.fileSystem(path: 'my/dir/');

      await expectLater(directory.delete(), completes);
    });

    group('calling methods after dispose', () {
      setUp(() async {
        CrossFilePlatform.instance = TestCrossFilePlatform(
          onCreatePlatformFileSystemXDirectory:
              (PlatformFileSystemXDirectoryCreationParams params) =>
                  TestFileSystemXDirectory(params),
        );
      });

      test('list does not throw', () async {
        final directory = FileSystemXDirectory('my/dir/');
        await directory.dispose();
        expect(() => directory.list(), returnsNormally);
      });

      test('listening to list stream after dispose throws AssertionError', () async {
        final directory = FileSystemXDirectory('my/dir/');
        final Stream<XEntity> stream = directory.list();
        await directory.dispose();
        await expectLater(stream.drain<void>(), throwsAssertionError);
      });

      test('createFile throws AssertionError', () async {
        final directory = FileSystemXDirectory('my/dir/');
        await directory.dispose();
        await expectLater(directory.createFile('name'), throwsAssertionError);
      });

      test('createDirectory throws AssertionError', () async {
        final directory = FileSystemXDirectory('my/dir/');
        await directory.dispose();
        await expectLater(directory.createDirectory('name'), throwsAssertionError);
      });

      test('delete throws AssertionError', () async {
        final directory = FileSystemXDirectory('my/dir/');
        await directory.dispose();
        await expectLater(directory.delete(), throwsAssertionError);
      });
    });
  });
}
