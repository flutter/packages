// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:io';

import 'package:cross_file_darwin/cross_file_darwin.dart';
import 'package:cross_file_darwin/src/darwin_scoped_storage_cross_directory.dart';
import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker/leak_tracker.dart';
import 'package:path/path.dart' as path;

final Directory testDirectory = Directory(path.join(Directory.current.path, 'test'));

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

  test('finalizer callback is made when directory is garbage collected', () async {
    SecurityScopedDarwinScopedStorageXDirectory.finalizer = Finalizer<String>(
      expectAsync1((String uri) {
        expect(uri, testDirectory.uri.toString());
      }),
    );
    addTearDown(
      () => SecurityScopedDarwinScopedStorageXDirectory.finalizer =
          SecurityScopedDarwinScopedStorageXDirectory.defaultFinalizer,
    );

    final WeakReference<SecurityScopedDarwinScopedStorageXDirectory> dir =
        await _createAndDropDirectory();

    await forceGC(fullGcCycles: defaultNumberOfGcCycles);
    await pumpEventQueue();
    expect(dir.target, isNull);
  });

  test('finalizer callback is not made when autoRevokeAccessToResource is false', () async {
    SecurityScopedDarwinScopedStorageXDirectory.finalizer = Finalizer<String>(
      expectAsync1((String uri) {}, count: 0),
    );
    addTearDown(
      () => SecurityScopedDarwinScopedStorageXDirectory.finalizer =
          SecurityScopedDarwinScopedStorageXDirectory.defaultFinalizer,
    );

    final WeakReference<SecurityScopedDarwinScopedStorageXDirectory> dir =
        await _createAndDropDirectory(autoRevokeAccessToResource: false);

    await forceGC(fullGcCycles: defaultNumberOfGcCycles);
    await pumpEventQueue();
    expect(dir.target, isNull);
  });

  test(
    'finalizer callback is not made when directory is garbage collected after being disposed',
    () async {
      SecurityScopedDarwinScopedStorageXDirectory.finalizer = Finalizer<String>(
        expectAsync1((_) {}, count: 0),
      );
      addTearDown(
        () => SecurityScopedDarwinScopedStorageXDirectory.finalizer =
            SecurityScopedDarwinScopedStorageXDirectory.defaultFinalizer,
      );

      final WeakReference<SecurityScopedDarwinScopedStorageXDirectory> dir =
          await _createAndDropDirectory(dispose: true);

      await forceGC(fullGcCycles: defaultNumberOfGcCycles);
      await pumpEventQueue();
      expect(dir.target, isNull);
    },
    skip: !Platform.isMacOS
        ? 'The ObjectiveC method called in `dispose` only works on macOS.'
        : false,
  );

  test(
    'finalizer is not detached after disposed is called once',
    () async {
      final finalizer = Finalizer<String>(expectAsync1((_) {}));
      addTearDown(
        () => SecurityScopedDarwinScopedStorageXDirectory.finalizer =
            SecurityScopedDarwinScopedStorageXDirectory.defaultFinalizer,
      );

      final WeakReference<SecurityScopedDarwinScopedStorageXDirectory> directory =
          await _createAndDisposeFileTwice(finalizer);

      await forceGC(fullGcCycles: defaultNumberOfGcCycles);
      await pumpEventQueue();
      expect(directory.target, isNull);
    },
    skip: !Platform.isMacOS
        ? 'The ObjectiveC method called in `dispose` only works on macOS.'
        : false,
  );
}

// Allocate and register the instance inside a non-inlined helper so the
// async test frame does not retain a hidden stack/register reference to
// the object across `await forceGC()`.
@pragma('vm:never-inline')
Future<WeakReference<SecurityScopedDarwinScopedStorageXDirectory>> _createAndDropDirectory({
  bool dispose = false,
  bool autoRevokeAccessToResource = true,
}) async {
  final dir = SecurityScopedDarwinScopedStorageXDirectory(
    DarwinScopedStorageXDirectoryCreationParams.securityScoped(
      uri: testDirectory.uri.toString(),
      autoRevokeAccessToResource: autoRevokeAccessToResource,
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
Future<WeakReference<SecurityScopedDarwinScopedStorageXDirectory>> _createAndDisposeFileTwice(
  Finalizer<String> finalizer,
) async {
  final directory = SecurityScopedDarwinScopedStorageXDirectory(
    PlatformScopedStorageXDirectoryCreationParams(uri: testDirectory.uri.toString()),
  );
  await directory.dispose();

  SecurityScopedDarwinScopedStorageXDirectory.finalizer = finalizer;
  addTearDown(
    () => SecurityScopedDarwinScopedStorageXDirectory.finalizer =
        SecurityScopedDarwinScopedStorageXDirectory.defaultFinalizer,
  );

  // Attach finalizer to file again. This finalizer callback should trigger
  // because it isn't removed after the second dispose.
  SecurityScopedDarwinScopedStorageXDirectory.finalizer.attach(directory, '', detach: directory);
  await directory.dispose();

  return WeakReference(directory);
}
