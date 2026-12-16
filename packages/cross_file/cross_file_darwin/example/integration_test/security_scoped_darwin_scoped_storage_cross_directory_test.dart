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
    final testDirectory = Directory('my/dir/');

    final directory = PlatformScopedStorageXDirectory(
      PlatformScopedStorageXDirectoryCreationParams(uri: testDirectory.uri.toString()),
    );

    expect(directory.toFilePath(), testDirectory.path);
  });

  testWidgets('toFilePath with a path with spaces', (_) async {
    final directory = PlatformScopedStorageXDirectory(
      const PlatformScopedStorageXDirectoryCreationParams(uri: 'my/dir name/'),
    );

    expect(directory.toFilePath(), 'my/dir name/');
  });

  testWidgets('toFilePath with a path with uri encoded spaces', (_) async {
    final directory = PlatformScopedStorageXDirectory(
      const PlatformScopedStorageXDirectoryCreationParams(uri: 'file:///my/dir%20name/'),
    );

    expect(directory.toFilePath(), '/my/dir name/');
  });

  testWidgets('toFilePath path does not contain a scheme', (_) async {
    final testDirectory = Directory('/my/dir/');

    final directory = PlatformScopedStorageXDirectory(
      PlatformScopedStorageXDirectoryCreationParams(uri: testDirectory.uri.toString()),
    );

    expect(testDirectory.uri.toString(), startsWith('file:'));
    expect(directory.toFilePath(), isNot(startsWith('file:')));
  });
}
