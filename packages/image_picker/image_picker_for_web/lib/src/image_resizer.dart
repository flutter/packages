// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:js_interop';
import 'dart:math';
import 'dart:ui';

import 'package:cross_file_web/cross_file_web.dart';
import 'package:flutter/cupertino.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';
import 'package:web/web.dart' as web;

import 'image_resizer_utils.dart';
import 'mime_type_utils.dart';

/// Helper class that resizes images.
class ImageResizer {
  /// Resizes the image if needed.
  ///
  /// (Does not support gif images)
  Future<XFile> resizeImageIfNeeded(
    XFile file,
    int? maxWidth,
    int? maxHeight,
    int? imageQuality,
  ) async {
    final String? mimeType = await tryGetMimeType(file);
    if (!imageResizeNeeded(maxWidth, maxHeight, imageQuality) || mimeType == 'image/gif') {
      // Implement maxWidth and maxHeight for image/gif
      return file;
    }
    try {
      final web.HTMLImageElement imageElement = await loadImage(file.uri);
      final web.HTMLCanvasElement canvas = resizeImageElement(imageElement, maxWidth, maxHeight);
      final XFile resizedImage = await writeCanvasToFile(file, canvas, imageQuality, mimeType);

      await file.dispose();
      return resizedImage;
    } catch (e) {
      return file;
    }
  }

  /// Loads the `blobUrl` into a [web.HTMLImageElement].
  Future<web.HTMLImageElement> loadImage(String blobUrl) {
    final imageLoadCompleter = Completer<web.HTMLImageElement>();
    final imageElement = web.HTMLImageElement();
    imageElement
      ..src = blobUrl
      ..onLoad.listen((web.Event event) {
        imageLoadCompleter.complete(imageElement);
      })
      ..onError.listen((web.Event event) {
        const exception = 'Error while loading image.';
        imageElement.remove();
        imageLoadCompleter.completeError(exception);
      });
    return imageLoadCompleter.future;
  }

  /// Resizing the image in a canvas to fit the [maxWidth], [maxHeight] constraints.
  web.HTMLCanvasElement resizeImageElement(
    web.HTMLImageElement source,
    int? maxWidth,
    int? maxHeight,
  ) {
    final Size newImageSize = calculateSizeOfDownScaledImage(
      Size(source.width.toDouble(), source.height.toDouble()),
      maxWidth,
      maxHeight,
    );
    final canvas = web.HTMLCanvasElement()
      ..width = newImageSize.width.toInt()
      ..height = newImageSize.height.toInt();
    final web.CanvasRenderingContext2D context = canvas.context2D;
    if (maxHeight == null && maxWidth == null) {
      context.drawImage(source, 0, 0);
    } else {
      context.drawImage(source, 0, 0, canvas.width.toDouble(), canvas.height.toDouble());
    }
    return canvas;
  }

  /// Converts a canvas element to [XFile].
  ///
  /// [imageQuality] is only supported for jpeg and webp images.
  @visibleForTesting
  Future<XFile> writeCanvasToFile(
    XFile originalFile,
    web.HTMLCanvasElement canvas,
    int? imageQuality,
    String? mimeType,
  ) async {
    final double calculatedImageQuality = (min(imageQuality ?? 100, 100)) / 100.0;
    final completer = Completer<XFile>();
    final String? originalFilename = await originalFile.name();
    final web.BlobCallback blobCallback = (web.Blob? blob) {
      if (blob == null) {
        completer.completeError(Exception('Failed to write canvas to Blob.'));
      }

      completer.complete(
        ScopedStorageXFile.fromCreationParams(
          WebScopedStorageXFileCreationParams.fromBlob(
            web.File(
              [blob!].toJS,
              'scaled_${originalFilename ?? 'image'}',
              web.FilePropertyBag(type: blob.type),
            ),
            autoRevokeObjectUrl: false,
          ),
        ),
      );
    }.toJS;

    canvas.toBlob(blobCallback, mimeType ?? '', calculatedImageQuality.toJS);
    return completer.future;
  }
}
