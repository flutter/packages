// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:io';

import 'package:cross_file_darwin/cross_file_darwin.dart';
import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

final String testPath = path.join(Directory.current.path, 'test');
final Directory testDirectory = Directory(testPath);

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

  test('toFilePath', () {
    final directory = PlatformScopedStorageXDirectory(
      PlatformScopedStorageXDirectoryCreationParams(
        uri: path.join(Directory.current.path, 'test/'),
      ),
    );

    expect(directory.toFilePath(), path.join(Directory.current.path, 'test/'));
  });

  test('toFilePath with a path with spaces', () {
    final directory = PlatformScopedStorageXDirectory(
      PlatformScopedStorageXDirectoryCreationParams(uri: path.join('my', 'dir name')),
    );

    expect(directory.toFilePath(), path.join('my', 'dir name'));
  });

  test('toFilePath with a path with uri encoded spaces', () {
    final ioDirectory = Directory(path.join('/my', 'dir%20name/'));
    final directory = PlatformScopedStorageXDirectory(
      PlatformScopedStorageXDirectoryCreationParams(uri: ioDirectory.uri.toString()),
    );

    expect(directory.toFilePath(), path.join('/my', 'dir%20name/'));
  });

  test('toFilePath adds trailing slash', () {
    final ioDirectory = Directory(path.join('dir'));
    final directory = PlatformScopedStorageXDirectory(
      PlatformScopedStorageXDirectoryCreationParams(uri: ioDirectory.uri.toString()),
    );

    expect(directory.toFilePath(), path.join('dir/'));
  });

  test('toFilePath path does not contain a scheme', () {
    final directory = PlatformScopedStorageXDirectory(
      PlatformScopedStorageXDirectoryCreationParams(uri: testDirectory.uri.toString()),
    );

    expect(directory.toFilePath(), isNot(startsWith('file:')));
  });
}
