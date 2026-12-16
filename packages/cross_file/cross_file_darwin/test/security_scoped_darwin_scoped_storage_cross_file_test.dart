// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:cross_file_darwin/cross_file_darwin.dart';
import 'package:cross_file_darwin/src/darwin_scoped_storage_cross_file.dart';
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


  test('openWrite', () async {
    final Directory tempDir = Directory.systemTemp.createTempSync();
    final tempFile = File(path.join(tempDir.path, 'temp_file.txt'));
    addTearDown(() => tempDir.deleteSync(recursive: true));

    final file = PlatformScopedStorageXFile(
      PlatformScopedStorageXFileCreationParams(uri: tempFile.uri.toString()),
    );

    final StreamSink<Uint8List> sink = file.openWrite(const PlatformOpenWriteParams());
    sink.add(utf8.encode('hello openWrite'));
    await sink.close();

    expect(await tempFile.readAsString(), 'hello openWrite');
  });

  test('writeAsString completes normally', () async {
    final Directory tempDir = Directory.systemTemp.createTempSync();
    final tempFile = File(path.join(tempDir.path, 'temp_file.txt'));
    addTearDown(() => tempDir.deleteSync(recursive: true));

    final file = PlatformScopedStorageXFile(
      PlatformScopedStorageXFileCreationParams(uri: tempFile.uri.toString()),
    );

    await file.writeAsString(const PlatformWriteAsStringParams('hello writeAsString'));

    expect(await tempFile.readAsString(), 'hello writeAsString');
  });

  test('delete', () async {
    final Directory tempDir = Directory.systemTemp.createTempSync();
    final tempFile = File(path.join(tempDir.path, 'temp_file.txt'))
      ..writeAsStringSync('to be deleted');
    addTearDown(() => tempDir.deleteSync(recursive: true));

    final file = PlatformScopedStorageXFile(
      PlatformScopedStorageXFileCreationParams(uri: tempFile.uri.toString()),
    );

    expect(tempFile.existsSync(), isTrue);
    await file.delete(const PlatformFileDeleteParams());
    expect(tempFile.existsSync(), isFalse);
  });

  test(
    'DarwinScopedStorageXFileCreationParams.securityScoped defaults autoRevokeAccessToResource to true',
    () {
      final file = PlatformScopedStorageXFile(
        DarwinScopedStorageXFileCreationParams.securityScoped(uri: 'uri'),
      );

      expect(
        (file.params as SecurityScopedDarwinScopedStorageXFileCreationParams)
            .autoRevokeAccessToResource,
        true,
      );
    },
  );

  test(
    'DarwinScopedStorageXFileCreationParams.securityScoped passes autoRevokeAccessToResource set to false correctly',
    () {
      final file = PlatformScopedStorageXFile(
        DarwinScopedStorageXFileCreationParams.securityScoped(
          uri: 'uri',
          autoRevokeAccessToResource: false,
        ),
      );

      expect(
        (file.params as SecurityScopedDarwinScopedStorageXFileCreationParams)
            .autoRevokeAccessToResource,
        false,
      );
    },
  );
}
