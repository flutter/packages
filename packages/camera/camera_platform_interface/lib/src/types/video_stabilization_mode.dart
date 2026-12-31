// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';

/// The possible video stabilization modes that can be capturing video.
@immutable
final class VideoStabilizationMode {
  const VideoStabilizationMode._(this.name);

  /// Creates a [VideoStabilizationMode] from an arbitrary string value.
  ///
  /// Used by platform implementations and application code to instantiate
  /// custom or platform-specific video stabilization modes.
  const VideoStabilizationMode.fromString(this.name);

  /// The underlying string identifier of this video stabilization mode.
  final String name;

  /// Video stabilization is disabled.
  static const VideoStabilizationMode off = VideoStabilizationMode._('off');

  /// Least stabilized video stabilization mode with the least latency.
  static const VideoStabilizationMode level1 = VideoStabilizationMode._('level1');

  /// More stabilized video with more latency.
  static const VideoStabilizationMode level2 = VideoStabilizationMode._('level2');

  /// Most stabilized video with the most latency.
  static const VideoStabilizationMode level3 = VideoStabilizationMode._('level3');

  /// Predefined constants known at compile time to this package.
  ///
  /// Does not include custom or third-party platform constants.
  static const List<VideoStabilizationMode> knownValues = <VideoStabilizationMode>[
    off,
    level1,
    level2,
    level3,
  ];

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is VideoStabilizationMode && other.name == name;

  @override
  int get hashCode => name.hashCode;

  @override
  String toString() => 'VideoStabilizationMode.$name';
}
