// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
import 'dart:async';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import 'src/messages.g.dart';

// Converts an [ImageSource] to the corresponding Pigeon API enum value.
SourceType _convertSource(ImageSource source) {
  switch (source) {
    case ImageSource.camera:
      return SourceType.camera;
    case ImageSource.gallery:
      return SourceType.gallery;
  }
  // The enum comes from a different package, which could get a new value at
  // any time, so a fallback case is necessary. Since there is no reasonable
  // default behavior, throw to alert the client that they need an updated
  // version. This is deliberately outside the switch rather than a `default`
  // so that the linter will flag the switch as needing an update.
  // ignore: dead_code
  throw UnimplementedError('Unknown source: $source');
}

// Converts a [CameraDevice] to the corresponding Pigeon API enum value.
SourceCamera _convertCamera(CameraDevice camera) {
  switch (camera) {
    case CameraDevice.front:
      return SourceCamera.front;
    case CameraDevice.rear:
      return SourceCamera.rear;
  }
  // The enum comes from a different package, which could get a new value at
  // any time, so a fallback case is necessary. Since there is no reasonable
  // default behavior, throw to alert the client that they need an updated
  // version. This is deliberately outside the switch rather than a `default`
  // so that the linter will flag the switch as needing an update.
  // ignore: dead_code
  throw UnimplementedError('Unknown camera: $camera');
}

/// An implementation of [ImagePickerPlatform] for iOS.
base class ImagePickerIOS extends ImagePickerPlatform {
  /// Creates a new plugin implementation instance.
  ImagePickerIOS({@visibleForTesting ImagePickerApi? api}) : _hostApi = api ?? ImagePickerApi();

  final ImagePickerApi _hostApi;

  /// Registers this class as the default platform implementation.
  static void registerWith() {
    ImagePickerPlatform.instance = ImagePickerIOS();
  }

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    ImagePickerOptions options = const ImagePickerOptions(),
  }) async {
    _verifyImageOptions(options.imageOptions);

    final String? path = await _hostApi.pickImage(
      SourceSpecification(
        type: _convertSource(source),
        camera: _convertCamera(options.preferredCameraDevice),
      ),
      MaxSize(
        width: options.imageOptions.maxWidth?.toDouble(),
        height: options.imageOptions.maxHeight?.toDouble(),
      ),
      options.imageOptions.imageQuality,
      options.imageOptions.requestFullMetadata,
    );

    return path != null ? _toXFile(path) : null;
  }

  @override
  Future<List<XFile>> pickMultiImage({
    MultiImagePickerOptions options = const MultiImagePickerOptions(),
  }) async {
    _verifyImageOptions(options.imageOptions);

    final int? limit = options.limit;
    if (limit != null && limit < 2) {
      throw RangeError.range(limit, 2, null, 'limit');
    }

    final List<String> paths = await _hostApi.pickMultiImage(
      MaxSize(
        width: options.imageOptions.maxWidth?.toDouble(),
        height: options.imageOptions.maxHeight?.toDouble(),
      ),
      options.imageOptions.imageQuality,
      options.imageOptions.requestFullMetadata,
      limit,
    );

    return paths.map(_toXFile).toList();
  }

  @override
  Future<List<XFile>> pickMedia({required MediaPickerOptions options}) async {
    _verifyImageOptions(options.imageOptions);

    final bool allowMultiple = options.allowMultiple;
    final int? limit = options.limit;

    if (!allowMultiple && limit != null) {
      throw ArgumentError.value(
        allowMultiple,
        'allowMultiple',
        'cannot be false, when limit is not null',
      );
    }

    if (limit != null && limit < 2) {
      throw ArgumentError.value(limit, 'limit', 'cannot be lower than 2');
    }

    final selectionOptions = MediaSelectionOptions(
      maxSize: MaxSize(
        width: options.imageOptions.maxWidth?.toDouble(),
        height: options.imageOptions.maxHeight?.toDouble(),
      ),
      imageQuality: options.imageOptions.imageQuality,
      requestFullMetadata: options.imageOptions.requestFullMetadata,
      allowMultiple: options.allowMultiple,
      limit: options.limit,
    );

    return (await _hostApi.pickMedia(selectionOptions)).map(_toXFile).toList();
  }

  void _verifyImageOptions(ImageOptions options) {
    if (options.imageQuality case final int imageQuality) {
      RangeError.checkValueInInterval(imageQuality, 0, 100, 'imageQuality');
    }
    if (options.maxWidth case final int maxWidth) {
      RangeError.checkNotNegative(maxWidth, 'maxWidth');
    }
    if (options.maxHeight case final int maxHeight) {
      RangeError.checkNotNegative(maxHeight, 'maxHeight');
    }
  }

  @override
  Future<XFile?> pickVideo({
    required ImageSource source,
    VideoPickerOptions options = const VideoPickerOptions(),
  }) async {
    final Duration? maxDuration = options.videoOptions.maxDuration;
    if (maxDuration != null && (maxDuration.isNegative || maxDuration == Duration.zero)) {
      throw ArgumentError.value(maxDuration, 'maxDuration', 'must be greater than zero.');
    }

    final String? path = await _hostApi.pickVideo(
      SourceSpecification(
        type: _convertSource(source),
        camera: _convertCamera(options.preferredCameraDevice),
      ),
      options.videoOptions.maxDuration?.inSeconds,
    );
    return path != null ? _toXFile(path) : null;
  }

  @override
  Future<List<XFile>> pickMultiVideo({
    MultiVideoPickerOptions options = const MultiVideoPickerOptions(),
  }) async {
    final Duration? maxDuration = options.videoOptions.maxDuration;
    if (maxDuration != null && (maxDuration.isNegative || maxDuration == Duration.zero)) {
      throw ArgumentError.value(maxDuration, 'maxDuration', 'must be greater than zero.');
    }

    final int? limit = options.limit;
    if (limit != null && limit < 2) {
      throw RangeError.range(limit, 2, null, 'limit');
    }

    return (await _hostApi.pickMultiVideo(
      options.videoOptions.maxDuration?.inSeconds,
      options.limit,
    )).map(_toXFile).toList();
  }

  XFile _toXFile(String path) {
    return XFile.fileSystem(path: path);
  }
}
