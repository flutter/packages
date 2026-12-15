// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';

/// The format in which images should be returned from the camera.
@immutable
final class ImageFileFormat {
  const ImageFileFormat._(this.name);

  /// Creates an [ImageFileFormat] from an arbitrary string value.
  ///
  /// Used by platform implementations and application code to instantiate
  /// custom or platform-specific image file formats.
  const ImageFileFormat.fromString(this.name);

  /// The underlying string identifier of this image file format.
  final String name;

  /// The JPEG format.
  static const ImageFileFormat jpeg = ImageFileFormat._('jpeg');

  /// The HEIF format.
  ///
  /// HEIF is a file format name that refers to High Efficiency Image Format
  /// (HEIF). For iOS, this is only supported on versions 11+.
  static const ImageFileFormat heif = ImageFileFormat._('heif');

  /// Predefined constants known at compile time to this package.
  ///
  /// Does not include custom or third-party platform constants.
  static const List<ImageFileFormat> knownValues = <ImageFileFormat>[jpeg, heif];

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is ImageFileFormat && other.name == name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => 'ImageFileFormat.$name';
}
