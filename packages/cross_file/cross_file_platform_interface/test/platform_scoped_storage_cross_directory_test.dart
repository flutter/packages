// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlatformScopedStorageXDirectory', () {
    test('canWrite throws UnsupportedError by default', () async {
      final directory = ExtendsPlatformScopedStorageXDirectory(
        const PlatformScopedStorageXDirectoryCreationParams(uri: 'uri'),
      );

      await expectLater(
        directory.canWrite(),
        throwsUnsupportedError,
      );
    });
  });
}

final class ExtendsPlatformScopedStorageXDirectory
    extends PlatformScopedStorageXDirectory {
  ExtendsPlatformScopedStorageXDirectory(super.params) : super.implementation();

  @override
  Future<bool> canRead() async => false;

  @override
  Future<void> dispose() async {}

  @override
  Future<bool> exists() async => false;

  @override
  Stream<PlatformXEntity> list(PlatformListParams params) =>
      const Stream<PlatformXEntity>.empty();
}
