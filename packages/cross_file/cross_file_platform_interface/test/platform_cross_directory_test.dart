// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlatformXDirectory', () {
    test('createFile throws UnsupportedError by default', () async {
      final directory = ExtendsPlatformXDirectory(
        const PlatformXDirectoryCreationParams(uri: 'uri'),
      );

      await expectLater(
        directory.createFile(const PlatformCreateFileParams('name')),
        throwsUnsupportedError,
      );
    });

    test('createDirectory throws UnsupportedError by default', () async {
      final directory = ExtendsPlatformXDirectory(
        const PlatformXDirectoryCreationParams(uri: 'uri'),
      );

      await expectLater(
        directory.createDirectory(const PlatformCreateDirectoryParams('name')),
        throwsUnsupportedError,
      );
    });

    test('delete throws UnsupportedError by default', () async {
      final directory = ExtendsPlatformXDirectory(
        const PlatformXDirectoryCreationParams(uri: 'uri'),
      );

      await expectLater(
        directory.delete(const PlatformDirectoryDeleteParams()),
        throwsUnsupportedError,
      );
    });
  });
}

final class ExtendsPlatformXDirectory extends PlatformXDirectory {
  ExtendsPlatformXDirectory(super.params);

  @override
  Future<bool> exists() async => false;

  @override
  Stream<PlatformXEntity> list(PlatformListParams params) => const Stream<PlatformXEntity>.empty();
}
