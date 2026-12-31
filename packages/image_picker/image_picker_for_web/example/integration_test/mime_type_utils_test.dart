// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:js_interop';
import 'dart:typed_data';

import 'package:cross_file_web/cross_file_web.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_for_web/src/mime_type_utils.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:integration_test/integration_test.dart';
import 'package:web/web.dart' as web;

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('tryGetMimeType uses file name first', (_) async {
    final file = ScopedStorageXFile.fromCreationParams(
      WebScopedStorageXFileCreationParams.fromBytes(
        Uint8List(0),
        fileName: 'file.txt',
        autoRevokeObjectUrl: false,
      ),
    );

    final String? mimeType = await tryGetMimeType(file);
    expect(mimeType, 'text/plain');
  });

  testWidgets('tryGetMimeType falls back to blob type', (_) async {
    final testBlob = web.Blob(['Hello, World!'.toJS].toJS, web.BlobPropertyBag(type: 'text/plain'));

    final file = ScopedStorageXFile.fromCreationParams(
      WebScopedStorageXFileCreationParams.fromBlob(testBlob, autoRevokeObjectUrl: false),
    );

    final String? mimeType = await tryGetMimeType(file);
    expect(mimeType, 'text/plain');
  });

  testWidgets(
    'tryGetMimeType falls back to blob type if file name returns null from lookupMimeType',
    (_) async {
      final testFile = web.File(
        ['Hello, World!'.toJS].toJS,
        'myFile',
        web.FilePropertyBag(type: 'text/plain'),
      );
      final file = ScopedStorageXFile.fromCreationParams(
        WebScopedStorageXFileCreationParams.fromBlob(testFile, autoRevokeObjectUrl: false),
      );

      final String? mimeType = await tryGetMimeType(file);
      expect(mimeType, 'text/plain');
    },
  );

  testWidgets('tryGetMimeType returns null if blob type is empty', (_) async {
    final testBlob = web.Blob(['Hello, World!'.toJS].toJS);

    final file = ScopedStorageXFile.fromCreationParams(
      WebScopedStorageXFileCreationParams.fromBlob(testBlob, autoRevokeObjectUrl: false),
    );

    final String? mimeType = await tryGetMimeType(file);
    expect(mimeType, isNull);
  });
}
