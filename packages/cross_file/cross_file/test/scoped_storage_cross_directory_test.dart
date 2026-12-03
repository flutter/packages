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

      test('list does not throw AssertionError', () async {
        final directory = ScopedStorageXDirectory(uri: 'my/dir/');
        await directory.dispose();
        expect(() => directory.list(), isNot(throwsAssertionError));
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
    });
  });
}
