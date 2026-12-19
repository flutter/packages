// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:io';

import 'package:cross_file_darwin/cross_file_darwin.dart';
import 'package:cross_file_darwin/src/darwin_scoped_storage_cross_directory.dart';
import 'package:cross_file_darwin/src/darwin_scoped_storage_cross_file.dart';
import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

final Directory testDirectory = Directory(path.join(Directory.current.path, 'test'));

void main() {
  setUp(() {
    CrossFilePlatform.instance = CrossFileDarwin();
  });

  test('exists', () async {
    final directory = PlatformScopedStorageXDirectory(
      PlatformScopedStorageXDirectoryCreationParams(uri: testDirectory.uri.toString()),
    );

    expect(await directory.exists(), testDirectory.existsSync());
  });

  test('list', () async {
    final directory = PlatformScopedStorageXDirectory(
      PlatformScopedStorageXDirectoryCreationParams(uri: testDirectory.uri.toString()),
    );

    expect(
      (await directory.list(const PlatformListParams()).toList()).map(
        (PlatformXEntity entity) => entity.params.uri,
      ),
      (await testDirectory.list().toList()).map((FileSystemEntity entity) => entity.uri.toString()),
    );
  });

  test('createFile', () async {
    final Directory tempDir = Directory.systemTemp.createTempSync();
    addTearDown(() => tempDir.deleteSync(recursive: true));

    final directory = PlatformScopedStorageXDirectory(
      PlatformScopedStorageXDirectoryCreationParams(uri: tempDir.uri.toString()),
    );

    final PlatformXFile file = await directory.createFile(
      const PlatformCreateFileParams('new_file.txt'),
    );

    final String fileUri = path.join(tempDir.path, 'new_file.txt');
    expect(file.params.uri, Uri.file(fileUri).toString());
    expect(File(fileUri).existsSync(), isTrue);
  });

  test('createDirectory', () async {
    final Directory tempDir = Directory.systemTemp.createTempSync();
    addTearDown(() => tempDir.deleteSync(recursive: true));

    final directory = PlatformScopedStorageXDirectory(
      PlatformScopedStorageXDirectoryCreationParams(uri: tempDir.uri.toString()),
    );

    final PlatformXDirectory subDirectory = await directory.createDirectory(
      const PlatformCreateDirectoryParams('new_dir'),
    );

    final String subDirectoryUri = path.join(tempDir.path, 'new_dir');
    expect(subDirectory.params.uri, Uri.directory(subDirectoryUri).toString());
    expect(Directory(subDirectoryUri).existsSync(), isTrue);
  });

  test('delete', () async {
    final Directory tempDir = Directory.systemTemp.createTempSync();
    final testDir = Directory(path.join(tempDir.path, 'testDir'))..createSync();
    addTearDown(() => tempDir.deleteSync(recursive: true));

    final dir = PlatformScopedStorageXDirectory(
      PlatformScopedStorageXDirectoryCreationParams(uri: testDir.uri.toString()),
    );

    expect(testDir.existsSync(), isTrue);
    await dir.delete(const PlatformDirectoryDeleteParams());
    expect(testDir.existsSync(), isFalse);
  });

  test('list returns entities with same value for autoRevokeAccessToResource', () async {
    final tempDir = Directory(path.join(Directory.systemTemp.path, 'cross_file_darwin_temp'));
    tempDir.createSync();
    addTearDown(() => tempDir.deleteSync(recursive: true));

    Directory(path.join(tempDir.path, 'myDir')).createSync();
    File(path.join(tempDir.path, 'myFile.txt')).createSync();

    // Check false
    final falseDirectory = PlatformScopedStorageXDirectory(
      DarwinScopedStorageXDirectoryCreationParams.securityScoped(
        uri: tempDir.uri.toString(),
        autoRevokeAccessToResource: false,
      ),
    );

    final List<PlatformXEntity> falseEntities = await falseDirectory
        .list(const PlatformListParams())
        .toList();

    expect(falseEntities, isNotEmpty);
    expect(
      falseEntities.every((PlatformXEntity entity) {
        switch (entity.params) {
          case final SecurityScopedDarwinScopedStorageXDirectoryCreationParams params:
            return !params.autoRevokeAccessToResource;
          case final SecurityScopedDarwinScopedStorageXFileCreationParams params:
            return !params.autoRevokeAccessToResource;
        }

        throw UnsupportedError('Unknown params: ${entity.params}');
      }),
      isTrue,
    );

    // Check true
    final trueDirectory = PlatformScopedStorageXDirectory(
      DarwinScopedStorageXDirectoryCreationParams.securityScoped(uri: tempDir.uri.toString()),
    );

    final List<PlatformXEntity> trueEntities = await trueDirectory
        .list(const PlatformListParams())
        .toList();

    expect(trueEntities, isNotEmpty);
    expect(
      trueEntities.every((PlatformXEntity entity) {
        switch (entity.params) {
          case final SecurityScopedDarwinScopedStorageXDirectoryCreationParams params:
            return params.autoRevokeAccessToResource;
          case final SecurityScopedDarwinScopedStorageXFileCreationParams params:
            return params.autoRevokeAccessToResource;
        }

        throw UnsupportedError('Unknown params: ${entity.params}');
      }),
      isTrue,
    );
  });

  test(
    'DarwinScopedStorageXDirectoryCreationParams.securityScoped defaults autoRevokeAccessToResource to true',
    () {
      final directory = PlatformScopedStorageXDirectory(
        DarwinScopedStorageXDirectoryCreationParams.securityScoped(uri: 'uri'),
      );

      expect(
        (directory.params as SecurityScopedDarwinScopedStorageXDirectoryCreationParams)
            .autoRevokeAccessToResource,
        true,
      );
    },
  );

  test(
    'DarwinScopedStorageXDirectoryCreationParams.securityScoped passes autoRevokeAccessToResource set to false correctly',
    () {
      final directory = PlatformScopedStorageXDirectory(
        DarwinScopedStorageXDirectoryCreationParams.securityScoped(
          uri: 'uri',
          autoRevokeAccessToResource: false,
        ),
      );

      expect(
        (directory.params as SecurityScopedDarwinScopedStorageXDirectoryCreationParams)
            .autoRevokeAccessToResource,
        false,
      );
    },
  );
}
