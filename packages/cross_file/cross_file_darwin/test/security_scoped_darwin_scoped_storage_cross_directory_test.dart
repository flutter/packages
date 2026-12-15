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
    () async {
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
    () async {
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
