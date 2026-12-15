// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:camera_platform_interface/src/types/video_stabilization_mode.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('VideoStabilizationMode.knownValues should contain 4 options', () {
    const List<VideoStabilizationMode> values = VideoStabilizationMode.knownValues;

    expect(values.length, 4);
    expect(values, <VideoStabilizationMode>[
      VideoStabilizationMode.off,
      VideoStabilizationMode.level1,
      VideoStabilizationMode.level2,
      VideoStabilizationMode.level3,
    ]);
  });

  test('VideoStabilizationMode.fromString supports value equality and toString', () {
    const custom = VideoStabilizationMode.fromString('cinematic');
    // Intentionally non-const to verify value equality when not identical.
    // ignore: prefer_const_constructors
    final predefinedMatch = VideoStabilizationMode.fromString('level1');

    expect(custom.name, 'cinematic');
    expect(custom.toString(), 'VideoStabilizationMode.cinematic');
    expect(predefinedMatch, VideoStabilizationMode.level1);
    expect(predefinedMatch.hashCode, VideoStabilizationMode.level1.hashCode);
    expect(custom, isNot(VideoStabilizationMode.level1));
  });
}
