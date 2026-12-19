// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';

/// Group of image formats that are comparable across Android and iOS platforms.
@immutable
final class ImageFormatGroup {
  const ImageFormatGroup._(this.name);

  /// Creates an [ImageFormatGroup] from an arbitrary string value.
  ///
  /// Used by platform implementations and application code to instantiate
  /// custom or platform-specific image format groups.
  const ImageFormatGroup.fromString(this.name);

  /// The underlying string identifier of this image format group.
  final String name;

  /// The image format does not fit into any specific group.
  static const ImageFormatGroup unknown = ImageFormatGroup._('unknown');

  /// Multi-plane YUV 420 format.
  ///
  /// This format is a generic YCbCr format, capable of describing any 4:2:0
  /// chroma-subsampled planar or semiplanar buffer (but not fully interleaved),
  /// with 8 bits per color sample.
  ///
  /// On Android, this is `android.graphics.ImageFormat.YUV_420_888`. See
  /// https://developer.android.com/reference/android/graphics/ImageFormat.html#YUV_420_888
  ///
  /// On iOS, this is `kCVPixelFormatType_420YpCbCr8BiPlanarVideoRange`. See
  /// https://developer.apple.com/documentation/corevideo/1563591-pixel_format_identifiers/kcvpixelformattype_420ypcbcr8biplanarvideorange?language=objc
  static const ImageFormatGroup yuv420 = ImageFormatGroup._('yuv420');

  /// 32-bit BGRA.
  ///
  /// On iOS, this is `kCVPixelFormatType_32BGRA`. See
  /// https://developer.apple.com/documentation/corevideo/1563591-pixel_format_identifiers/kcvpixelformattype_32bgra?language=objc
  static const ImageFormatGroup bgra8888 = ImageFormatGroup._('bgra8888');

  /// 32-big RGB image encoded into JPEG bytes.
  ///
  /// On Android, this is `android.graphics.ImageFormat.JPEG`. See
  /// https://developer.android.com/reference/android/graphics/ImageFormat#JPEG
  static const ImageFormatGroup jpeg = ImageFormatGroup._('jpeg');

  /// YCrCb format used for images, which uses the NV21 encoding format.
  ///
  /// On Android, this is `android.graphics.ImageFormat.NV21`. See
  /// https://developer.android.com/reference/android/graphics/ImageFormat#NV21
  static const ImageFormatGroup nv21 = ImageFormatGroup._('nv21');

  /// Predefined constants known at compile time to this package.
  ///
  /// Does not include custom or third-party platform constants.
  static const List<ImageFormatGroup> knownValues = <ImageFormatGroup>[
    unknown,
    yuv420,
    bgra8888,
    jpeg,
    nv21,
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is ImageFormatGroup && other.name == name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => 'ImageFormatGroup.$name';
}
