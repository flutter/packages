// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cross_file_web/cross_file_web.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:mime/mime.dart' as mime;
import 'package:web/web.dart' as web;

/// Attempts to retrieve the mime type for a file.
Future<String?> tryGetMimeType(XFile file) async {
  final String? name = await file.name();
  if (name != null) {
    final String? mimeType = mime.lookupMimeType(name);
    if (mimeType != null) {
      return mimeType;
    }
  }

  final web.Blob? blob = await file.getExtension<WebScopedStorageXFileExtension>()?.getBlob();
  if (blob != null && blob.type.isNotEmpty) {
    return blob.type;
  }

  return null;
}
