// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('PlatformXFile', () {
    test('openWrite throws UnsupportedError by default', () {
      final file = ExtendsPlatformXFile(const PlatformXFileCreationParams(uri: 'uri'));

      expect(() => file.openWrite(const PlatformOpenWriteParams()), throwsUnsupportedError);
    });

    test('writeAsString throws UnsupportedError by default', () async {
      final file = ExtendsPlatformXFile(const PlatformXFileCreationParams(uri: 'uri'));

      await expectLater(
        file.writeAsString(const PlatformWriteAsStringParams('test')),
        throwsUnsupportedError,
      );
    });

    test('delete throws UnsupportedError by default', () async {
      final file = ExtendsPlatformXFile(const PlatformXFileCreationParams(uri: 'uri'));

      await expectLater(file.delete(const PlatformFileDeleteParams()), throwsUnsupportedError);
    });
  });
}

final class ExtendsPlatformXFile extends PlatformXFile {
  ExtendsPlatformXFile(super.params);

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
