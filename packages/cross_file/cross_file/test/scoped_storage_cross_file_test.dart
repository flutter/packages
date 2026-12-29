// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';

import 'test_stubs.dart';

void main() {
  group('XFile', () {
    test('lastModified', () async {
      final lastModified = DateTime.now();
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXFile: (PlatformScopedStorageXFileCreationParams params) =>
            TestScopedStorageXFile(params, onLastModified: () async => lastModified),
      );

      final file = ScopedStorageXFile(uri: 'uri');

      expect(await file.lastModified(), lastModified);
    });

    test('length', () async {
      const length = 42;
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXFile: (PlatformScopedStorageXFileCreationParams params) =>
            TestScopedStorageXFile(params, onLength: () async => length),
      );

      final file = ScopedStorageXFile(uri: 'uri');

      expect(await file.length(), length);
    });

    test('openRead', () async {
      final data = <Uint8List>[
        Uint8List.fromList(<int>[5, 6]),
      ];
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXFile: (PlatformScopedStorageXFileCreationParams params) =>
            TestScopedStorageXFile(params, onOpenRead: () => Stream.fromIterable(data)),
      );

      final file = ScopedStorageXFile(uri: 'uri');

      expect(await file.openRead().toList(), data);
    });

    test('calling openRead with invalid range throws error on stream', () async {
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXFile: (PlatformScopedStorageXFileCreationParams params) =>
            TestScopedStorageXFile(params),
      );
      addTearDown(() => CrossFilePlatform.instance = null);

      final file = ScopedStorageXFile(uri: 'to/myFile.txt');

      final Stream<Uint8List> stream = file.openRead(-4);
      await expectLater(stream.drain<void>(), throwsRangeError);

      final Stream<Uint8List> stream2 = file.openRead(1, 1);
      await expectLater(stream2.drain<void>(), throwsRangeError);
    });

    test('readAsBytes', () async {
      final bytes = Uint8List.fromList(<int>[1, 2, 3]);
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXFile: (PlatformScopedStorageXFileCreationParams params) =>
            TestScopedStorageXFile(params, onReadAsBytes: () async => bytes),
      );

      final file = ScopedStorageXFile(uri: 'uri');

      expect(await file.readAsBytes(), bytes);
    });

    test('readAsString', () async {
      const message = 'Hello, World!';
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXFile: (PlatformScopedStorageXFileCreationParams params) =>
            TestScopedStorageXFile(
              params,
              onReadAsString: ({required Encoding encoding}) async => message,
            ),
      );

      final file = ScopedStorageXFile(uri: 'uri');

      expect(await file.readAsString(), message);
    });

    test('exists', () async {
      const exists = true;
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXFile: (PlatformScopedStorageXFileCreationParams params) =>
            TestScopedStorageXFile(params, onExists: () async => exists),
      );

      final file = ScopedStorageXFile(uri: 'uri');

      expect(await file.exists(), exists);
    });

    test('name', () async {
      const name = 'name';
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXFile: (PlatformScopedStorageXFileCreationParams params) =>
            TestScopedStorageXFile(params, onName: () async => name),
      );

      final file = ScopedStorageXFile(uri: 'uri');

      expect(await file.name(), name);
    });

    test('canRead', () async {
      const canRead = false;
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXFile: (PlatformScopedStorageXFileCreationParams params) =>
            TestScopedStorageXFile(params, onCanRead: () async => canRead),
      );

      final file = ScopedStorageXFile(uri: 'uri');

      expect(await file.canRead(), canRead);
    });

    test('canWrite', () async {
      const canWrite = false;
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXFile: (PlatformScopedStorageXFileCreationParams params) =>
            TestScopedStorageXFile(params, onCanWrite: () async => canWrite),
      );

      final file = ScopedStorageXFile(uri: 'uri');

      expect(await file.canWrite(), canWrite);
    });

    test('dispose', () async {
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXFile: (PlatformScopedStorageXFileCreationParams params) =>
            TestScopedStorageXFile(params, onDispose: expectAsync0(() async {})),
      );

      final file = ScopedStorageXFile(uri: 'uri');

      await file.dispose();
    });

    test('writeAsString', () async {
      const testString = 'Hello, World!';

      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXFile: (PlatformScopedStorageXFileCreationParams params) =>
            TestScopedStorageXFile(
              params,
              onWriteAsString: expectAsync1((PlatformWriteAsStringParams writeParams) async {
                expect(writeParams.contents, testString);
                expect(writeParams.encoding, utf8);
              }),
            ),
      );

      final file = ScopedStorageXFile(uri: 'uri');

      await expectLater(file.writeAsString(testString), completes);
    });

    test('openWrite', () async {
      final StreamSink<Uint8List> mockSink = StreamController<Uint8List>().sink;

      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXFile: (PlatformScopedStorageXFileCreationParams params) =>
            TestScopedStorageXFile(
              params,
              onOpenWrite: expectAsync1((PlatformOpenWriteParams params) {
                return mockSink;
              }),
            ),
      );

      final file = ScopedStorageXFile(uri: 'uri');

      expect(file.openWrite(), mockSink);
    });

    test('delete', () async {
      CrossFilePlatform.instance = TestCrossFilePlatform(
        onCreatePlatformScopedStorageXFile: (PlatformScopedStorageXFileCreationParams params) =>
            TestScopedStorageXFile(
              params,
              onDelete: expectAsync1((PlatformFileDeleteParams params) async {}),
            ),
      );

      final file = ScopedStorageXFile(uri: 'uri');

      await expectLater(file.delete(), completes);
    });

    group('calling methods after dispose', () {
      setUp(() async {
        CrossFilePlatform.instance = TestCrossFilePlatform(
          onCreatePlatformScopedStorageXFile: (PlatformScopedStorageXFileCreationParams params) =>
              TestScopedStorageXFile(params),
        );
      });

      test('lastModified throws AssertionError', () async {
        final file = ScopedStorageXFile(uri: 'to/myFile.txt');
        await file.dispose();
        await expectLater(() => file.lastModified(), throwsAssertionError);
      });

      test('length throws AssertionError', () async {
        final file = ScopedStorageXFile(uri: 'to/myFile.txt');
        await file.dispose();
        await expectLater(() => file.length(), throwsAssertionError);
      });

      test('calling openRead does not throw', () async {
        final file = ScopedStorageXFile(uri: 'to/myFile.txt');
        await file.dispose();
        expect(() => file.openRead(), returnsNormally);
      });

      test('listening to openRead stream after dispose throws AssertionError', () async {
        final file = ScopedStorageXFile(uri: 'to/myFile.txt');
        final Stream<Uint8List> stream = file.openRead();
        await file.dispose();
        await expectLater(stream.drain<void>(), throwsAssertionError);
      });

      test('readAsBytes throws AssertionError', () async {
        final file = ScopedStorageXFile(uri: 'to/myFile.txt');
        await file.dispose();
        await expectLater(() => file.readAsBytes(), throwsAssertionError);
      });

      test('readAsString throws AssertionError', () async {
        final file = ScopedStorageXFile(uri: 'to/myFile.txt');
        await file.dispose();
        await expectLater(() => file.readAsString(), throwsAssertionError);
      });

      test('name throws AssertionError', () async {
        final file = ScopedStorageXFile(uri: 'to/myFile.txt');
        await file.dispose();
        await expectLater(() => file.name(), throwsAssertionError);
      });

      test('canRead throws AssertionError', () async {
        final file = ScopedStorageXFile(uri: 'uri');
        await file.dispose();
        await expectLater(() => file.canRead(), throwsAssertionError);
      });

      test('openWrite throws AssertionError', () async {
        final file = ScopedStorageXFile(uri: 'to/myFile.txt');
        await file.dispose();
        expect(() => file.openWrite(), throwsAssertionError);
      });

      test('writeAsString throws AssertionError', () async {
        final file = ScopedStorageXFile(uri: 'to/myFile.txt');
        await file.dispose();
        await expectLater(file.writeAsString(''), throwsAssertionError);
      });

      test('delete throws AssertionError', () async {
        final file = ScopedStorageXFile(uri: 'to/myFile.txt');
        await file.dispose();
        await expectLater(file.delete(), throwsAssertionError);
      });

      test('canWrite throws AssertionError', () async {
        final file = ScopedStorageXFile(uri: 'to/myFile.txt');
        await file.dispose();
        await expectLater(file.canWrite(), throwsAssertionError);
      });
    });
  });
}
