// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:io';

import 'package:cross_file_darwin/cross_file_darwin.dart';
import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as path;

final File testFile = File(path.join(Directory.current.path, 'test', 'test_file.txt'));

void main() {
  setUp(() {
    CrossFilePlatform.instance = CrossFileDarwin();
  });

  test('lastModified', () async {
    final file = PlatformScopedStorageXFile(
      PlatformScopedStorageXFileCreationParams(uri: testFile.uri.toString()),
    );

    expect(await file.lastModified(), testFile.lastModifiedSync());
  });

  test('length', () async {
    final file = PlatformScopedStorageXFile(
      PlatformScopedStorageXFileCreationParams(uri: testFile.uri.toString()),
    );

    expect(await file.length(), await testFile.length());
  });

  test('openRead', () async {
    final file = PlatformScopedStorageXFile(
      PlatformScopedStorageXFileCreationParams(uri: testFile.uri.toString()),
    );

    expect(await file.openRead().toList(), await testFile.openRead().toList());
  });

  test('readAsBytes', () async {
    final file = PlatformScopedStorageXFile(
      PlatformScopedStorageXFileCreationParams(uri: testFile.uri.toString()),
    );

    expect(await file.readAsBytes(), await testFile.readAsBytes());
  });

  test('readAsString', () async {
    final file = PlatformScopedStorageXFile(
      PlatformScopedStorageXFileCreationParams(uri: testFile.uri.toString()),
    );

    expect(await file.readAsString(), await testFile.readAsString());
  });

  test('exists', () async {
    final file = PlatformScopedStorageXFile(
      PlatformScopedStorageXFileCreationParams(uri: testFile.uri.toString()),
    );

    expect(await file.exists(), testFile.existsSync());
  });

  test('name', () async {
    final file = PlatformScopedStorageXFile(
      PlatformScopedStorageXFileCreationParams(uri: testFile.uri.toString()),
    );

    expect(await file.name(), 'test_file.txt');
  });

  test('toFilePath', () {
    final file = PlatformScopedStorageXFile(
      PlatformScopedStorageXFileCreationParams(uri: testFile.uri.toString()),
    );

    expect(file.toFilePath(), testFile.path);
  });

  test('toFilePath with a path with spaces', () {
    final file = PlatformScopedStorageXFile(
      PlatformScopedStorageXFileCreationParams(uri: path.join('dir', 'my file.txt')),
    );

    expect(file.toFilePath(), path.join('dir', 'my file.txt'));
  });

  test('toFilePath with a path with spaces with uri encoded spaces', () {
    final ioFile = File(path.join('/dir', 'my%20file.txt'));
    final file = PlatformScopedStorageXFile(
      PlatformScopedStorageXFileCreationParams(uri: ioFile.uri.toString()),
    );

    expect(file.toFilePath(), ioFile.path);
  });

  test('toFilePath path does not contain a scheme', () {
    final file = PlatformScopedStorageXFile(
      PlatformScopedStorageXFileCreationParams(uri: testFile.uri.toString()),
    );

    expect(file.toFilePath(), isNot(startsWith('file:')));
  });
}
