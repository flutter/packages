// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:io';

import 'package:cross_file_darwin/src/darwin_scoped_storage_cross_file.dart';
import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:leak_tracker/leak_tracker.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('toFilePath', (_) async {
    final testFile = File('my/file.txt');

    final file = PlatformScopedStorageXFile(
      SecurityScopedDarwinScopedStorageXFileCreationParams(
        uri: testFile.uri.toString(),
        autoRevokeAccessToResource: false,
      ),
    );

    expect(file.toFilePath(), testFile.path);
  });

  testWidgets('toFilePath with absolute path', (_) async {
    final testFile = File('/my/file.txt');

    final file = PlatformScopedStorageXFile(
      SecurityScopedDarwinScopedStorageXFileCreationParams(
        uri: testFile.uri.toString(),
        autoRevokeAccessToResource: false,
      ),
    );

    expect(file.toFilePath(), testFile.path);
  });

  testWidgets('toFilePath with a path with spaces', (_) async {
    final file = PlatformScopedStorageXFile(
      SecurityScopedDarwinScopedStorageXFileCreationParams(
        uri: 'dir/my file.txt',
        autoRevokeAccessToResource: false,
      ),
    );

    expect(file.toFilePath(), 'dir/my file.txt');
  });

  testWidgets('toFilePath with a path with uri encoded spaces', (_) async {
    final file = PlatformScopedStorageXFile(
      SecurityScopedDarwinScopedStorageXFileCreationParams(
        uri: 'file:///dir/my%20file.txt',
        autoRevokeAccessToResource: false,
      ),
    );

    expect(file.toFilePath(), '/dir/my file.txt');
  });

  testWidgets('toFilePath path does not contain a scheme', (_) async {
    final testFile = File('/my/file.txt');

    final file = PlatformScopedStorageXFile(
      SecurityScopedDarwinScopedStorageXFileCreationParams(
        uri: testFile.uri.toString(),
        autoRevokeAccessToResource: false,
      ),
    );

    expect(testFile.uri.toString(), startsWith('file:'));
    expect(file.toFilePath(), isNot(startsWith('file:')));
  });

  testWidgets('finalizer callback is made when file is garbage collected', (_) async {
    const testUri = 'file.txt';
    final finalizer = Finalizer<String>(
      expectAsync1((String uri) {
        expect(uri, testUri);
      }),
    );

    final WeakReference<SecurityScopedDarwinScopedStorageXFile> file = await _createAndDropFile(
      finalizer,
      fileUri: testUri,
    );

    await forceGC(fullGcCycles: defaultNumberOfGcCycles);
    await pumpEventQueue();
    expect(file.target, isNull);

    // Maintain a reference to finalizer to prevent it from getting garbage
    // collected in AOT compilation.
    finalizer.detach(Object());
  });

  testWidgets('finalizer callback is not made when autoRevokeAccessToResource is false', (_) async {
    const testUri = 'file.txt';
    final finalizer = Finalizer<String>(expectAsync1((_) {}, count: 0));

    final WeakReference<SecurityScopedDarwinScopedStorageXFile> file = await _createAndDropFile(
      finalizer,
      fileUri: testUri,
      autoRevokeAccessToResource: false,
    );

    await forceGC(fullGcCycles: defaultNumberOfGcCycles);
    await pumpEventQueue();
    expect(file.target, isNull);

    // Maintain a reference to finalizer to prevent it from getting garbage
    // collected in AOT compilation.
    finalizer.detach(Object());
  });

  testWidgets(
    'finalizer callback is not made when file is garbage collected after being disposed',
    (_) async {
      const testUri = 'file.txt';
      final finalizer = Finalizer<String>(expectAsync1((_) {}, count: 0));

      final WeakReference<SecurityScopedDarwinScopedStorageXFile> file = await _createAndDropFile(
        finalizer,
        fileUri: testUri,
        dispose: true,
      );

      await forceGC(fullGcCycles: defaultNumberOfGcCycles);
      await pumpEventQueue();
      expect(file.target, isNull);

      // Maintain a reference to finalizer to prevent it from getting garbage
      // collected in AOT compilation.
      finalizer.detach(Object());
    },
  );

  testWidgets('finalizer is not detached after disposed is called once', (_) async {
    const testUri = 'file.txt';
    final finalizer = Finalizer<String>(
      expectAsync1((String uri) {
        expect(uri, 'reattached');
      }),
    );

    final WeakReference<SecurityScopedDarwinScopedStorageXFile> file =
        await _createAndDisposeFileTwice(finalizer, fileUri: testUri);

    await forceGC(fullGcCycles: defaultNumberOfGcCycles);
    await pumpEventQueue();
    expect(file.target, isNull);

    // Maintain a reference to finalizer to prevent it from getting garbage
    // collected in AOT compilation.
    finalizer.detach(Object());
  });
}

// Allocate and register the instance inside a non-inlined helper so the
// async test frame does not retain a hidden stack/register reference to
// the object across `await forceGC()`.
@pragma('vm:never-inline')
Future<WeakReference<SecurityScopedDarwinScopedStorageXFile>> _createAndDropFile(
  Finalizer<String> finalizer, {
  required String fileUri,
  bool dispose = false,
  bool autoRevokeAccessToResource = true,
}) async {
  final file = SecurityScopedDarwinScopedStorageXFile(
    SecurityScopedDarwinScopedStorageXFileCreationParams(
      uri: fileUri,
      autoRevokeAccessToResource: autoRevokeAccessToResource,
      finalizer: finalizer,
    ),
  );
  if (dispose) {
    await file.dispose();
  }
  return WeakReference(file);
}

// Allocate and register the instance inside a non-inlined helper so the
// async test frame does not retain a hidden stack/register reference to
// the object across `await forceGC()`.
@pragma('vm:never-inline')
Future<WeakReference<SecurityScopedDarwinScopedStorageXFile>> _createAndDisposeFileTwice(
  Finalizer<String> finalizer, {
  required String fileUri,
}) async {
  final file = SecurityScopedDarwinScopedStorageXFile(
    SecurityScopedDarwinScopedStorageXFileCreationParams(uri: fileUri, finalizer: finalizer),
  );
  await file.dispose();

  // Attach finalizer to file again. This finalizer callback should trigger
  // because it isn't removed after the second dispose.
  finalizer.attach(file, 'reattached', detach: file);
  await file.dispose();

  return WeakReference(file);
}
