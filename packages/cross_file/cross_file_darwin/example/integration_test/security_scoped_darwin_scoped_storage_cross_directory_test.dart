// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:io';

import 'package:cross_file_darwin/src/darwin_scoped_storage_cross_directory.dart';
import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:leak_tracker/leak_tracker.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('toFilePath', (_) async {
    final testDirectory = Directory('my/dir/');

    final directory = PlatformScopedStorageXDirectory(
      SecurityScopedDarwinScopedStorageXDirectoryCreationParams(
        uri: testDirectory.uri.toString(),
        autoRevokeAccessToResource: false,
      ),
    );

    expect(directory.toFilePath(), testDirectory.path);
  });

  testWidgets('toFilePath with absolute path', (_) async {
    final testDirectory = Directory('/my/dir/');

    final directory = PlatformScopedStorageXDirectory(
      SecurityScopedDarwinScopedStorageXDirectoryCreationParams(
        uri: testDirectory.uri.toString(),
        autoRevokeAccessToResource: false,
      ),
    );

    expect(directory.toFilePath(), testDirectory.path);
  });

  testWidgets('toFilePath with a path with spaces', (_) async {
    final directory = PlatformScopedStorageXDirectory(
      SecurityScopedDarwinScopedStorageXDirectoryCreationParams(
        uri: 'my/dir name/',
        autoRevokeAccessToResource: false,
      ),
    );

    expect(directory.toFilePath(), 'my/dir name/');
  });

  testWidgets('toFilePath with a path with uri encoded spaces', (_) async {
    final directory = PlatformScopedStorageXDirectory(
      SecurityScopedDarwinScopedStorageXDirectoryCreationParams(
        uri: 'file:///my/dir%20name/',
        autoRevokeAccessToResource: false,
      ),
    );

    expect(directory.toFilePath(), '/my/dir name/');
  });

  testWidgets('toFilePath path does not contain a scheme', (_) async {
    final testDirectory = Directory('/my/dir/');

    final directory = PlatformScopedStorageXDirectory(
      SecurityScopedDarwinScopedStorageXDirectoryCreationParams(
        uri: testDirectory.uri.toString(),
        autoRevokeAccessToResource: false,
      ),
    );

    expect(testDirectory.uri.toString(), startsWith('file:'));
    expect(directory.toFilePath(), isNot(startsWith('file:')));
  });

  testWidgets('finalizer callback is made when directory is garbage collected', (_) async {
    const testUri = 'my/dir/';
    final finalizer = Finalizer<String>(
      expectAsync1((String uri) {
        expect(uri, testUri);
      }),
    );

    final WeakReference<SecurityScopedDarwinScopedStorageXDirectory> dir =
        await _createAndDropDirectory(finalizer, dirUri: testUri);

    await forceGC(fullGcCycles: defaultNumberOfGcCycles);
    await pumpEventQueue();
    expect(dir.target, isNull);

    // Maintain a reference to finalizer to prevent it from getting garbage
    // collected in AOT compilation.
    finalizer.detach(Object());
  });

  testWidgets('finalizer callback is not made when autoRevokeAccessToResource is false', (_) async {
    const testUri = 'my/dir/';
    final finalizer = Finalizer<String>(expectAsync1((String uri) {}, count: 0));

    final WeakReference<SecurityScopedDarwinScopedStorageXDirectory> dir =
        await _createAndDropDirectory(
          finalizer,
          dirUri: testUri,
          autoRevokeAccessToResource: false,
        );

    await forceGC(fullGcCycles: defaultNumberOfGcCycles);
    await pumpEventQueue();
    expect(dir.target, isNull);

    // Maintain a reference to finalizer to prevent it from getting garbage
    // collected in AOT compilation.
    finalizer.detach(Object());
  });

  testWidgets(
    'finalizer callback is not made when directory is garbage collected after being disposed',
    (_) async {
      const testUri = 'my/dir/';
      final finalizer = Finalizer<String>(expectAsync1((_) {}, count: 0));

      final WeakReference<SecurityScopedDarwinScopedStorageXDirectory> dir =
          await _createAndDropDirectory(finalizer, dirUri: testUri, dispose: true);

      await forceGC(fullGcCycles: defaultNumberOfGcCycles);
      await pumpEventQueue();
      expect(dir.target, isNull);

      // Maintain a reference to finalizer to prevent it from getting garbage
      // collected in AOT compilation.
      finalizer.detach(Object());
    },
  );

  testWidgets('finalizer is not detached after disposed is called once', (_) async {
    const testUri = 'my/dir/';
    final finalizer = Finalizer<String>(
      expectAsync1((String uri) {
        expect(uri, 'reattached');
      }),
    );

    final WeakReference<SecurityScopedDarwinScopedStorageXDirectory> directory =
        await _createAndDisposeDirectoryTwice(finalizer, dirUri: testUri);

    await forceGC(fullGcCycles: defaultNumberOfGcCycles);
    await pumpEventQueue();
    expect(directory.target, isNull);

    // Maintain a reference to finalizer to prevent it from getting garbage
    // collected in AOT compilation.
    finalizer.detach(Object());
  });
}

// Allocate and register the instance inside a non-inlined helper so the
// async test frame does not retain a hidden stack/register reference to
// the object across `await forceGC()`.
@pragma('vm:never-inline')
Future<WeakReference<SecurityScopedDarwinScopedStorageXDirectory>> _createAndDropDirectory(
  Finalizer<String> finalizer, {
  required String dirUri,
  bool dispose = false,
  bool autoRevokeAccessToResource = true,
}) async {
  final dir = SecurityScopedDarwinScopedStorageXDirectory(
    SecurityScopedDarwinScopedStorageXDirectoryCreationParams(
      uri: dirUri,
      autoRevokeAccessToResource: autoRevokeAccessToResource,
      finalizer: finalizer,
    ),
  );
  if (dispose) {
    await dir.dispose();
  }
  return WeakReference(dir);
}

// Allocate and register the instance inside a non-inlined helper so the
// async test frame does not retain a hidden stack/register reference to
// the object across `await forceGC()`.
@pragma('vm:never-inline')
Future<WeakReference<SecurityScopedDarwinScopedStorageXDirectory>> _createAndDisposeDirectoryTwice(
  Finalizer<String> finalizer, {
  required String dirUri,
}) async {
  final directory = SecurityScopedDarwinScopedStorageXDirectory(
    SecurityScopedDarwinScopedStorageXDirectoryCreationParams(uri: dirUri, finalizer: finalizer),
  );
  await directory.dispose();

  // Attach finalizer to directory again. This finalizer callback should trigger
  // because it isn't removed after the second dispose.
  finalizer.attach(directory, 'reattached', detach: directory);
  await directory.dispose();

  return WeakReference(directory);
}
