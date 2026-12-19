// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlatformScopedStorageXFile', () {
    test('canWrite throws UnsupportedError by default', () async {
      final file = ExtendsPlatformScopedStorageXFile(
        const PlatformScopedStorageXFileCreationParams(uri: 'uri'),
      );

      await expectLater(file.canWrite(), throwsUnsupportedError);
    });
  });
}

final class ExtendsPlatformScopedStorageXFile extends PlatformScopedStorageXFile {
  ExtendsPlatformScopedStorageXFile(super.params) : super.implementation();

  @override
  Future<bool> canRead() async => false;

  @override
  Future<void> dispose() async {}

  @override
  Future<bool> exists() async => false;

  @override
  Future<DateTime?> lastModified() async => null;

  @override
  Future<int?> length() async => null;

  @override
  Future<String?> name() async => null;

  @override
  Stream<Uint8List> openRead([int? start, int? end]) => const Stream<Uint8List>.empty();

  @override
  Future<Uint8List> readAsBytes() async => Uint8List(0);

  @override
  Future<String> readAsString({Encoding encoding = utf8}) async => '';
}
