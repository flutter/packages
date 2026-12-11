// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:io';

import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('toFilePath', (_) async {
    final testFile = File('/my/file.txt');

    final file = PlatformScopedStorageXFile(
      PlatformScopedStorageXFileCreationParams(uri: testFile.uri.toString()),
    );

    expect(file.toFilePath(), testFile.path);
  });

  testWidgets('toFilePath with a path with spaces', (_) async {
    final file = PlatformScopedStorageXFile(
      const PlatformScopedStorageXFileCreationParams(uri: 'dir/my file.txt'),
    );

    expect(file.toFilePath(), 'dir/my file.txt');
  });

  testWidgets('toFilePath with a path with spaces with uri encoded spaces', (_) async {
    final file = PlatformScopedStorageXFile(
      const PlatformScopedStorageXFileCreationParams(uri: 'file:///dir/my%20file.txt'),
    );

    expect(file.toFilePath(), '/dir/my file.txt');
  });

  testWidgets('toFilePath path does not contain a scheme', (_) async {
    final testFile = File('/my/file.txt');

    final file = PlatformScopedStorageXFile(
      PlatformScopedStorageXFileCreationParams(uri: testFile.uri.toString()),
    );

    expect(testFile.uri.toString(), startsWith('file:'));
    expect(file.toFilePath(), isNot(startsWith('file:')));
  });
}
