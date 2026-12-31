// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:camera_platform_interface/src/types/types.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('$ImageFormatGroup tests', () {
    test('predefined constants expose expected names', () {
      expect(ImageFormatGroup.bgra8888.name, 'bgra8888');
      expect(ImageFormatGroup.yuv420.name, 'yuv420');
      expect(ImageFormatGroup.jpeg.name, 'jpeg');
      expect(ImageFormatGroup.nv21.name, 'nv21');
      expect(ImageFormatGroup.unknown.name, 'unknown');
    });

    test('knownValues contains all predefined constants', () {
      expect(ImageFormatGroup.knownValues, <ImageFormatGroup>[
        ImageFormatGroup.unknown,
        ImageFormatGroup.yuv420,
        ImageFormatGroup.bgra8888,
        ImageFormatGroup.jpeg,
        ImageFormatGroup.nv21,
      ]);
    });

    test('fromString creates instances with value equality', () {
      const custom = ImageFormatGroup.fromString('rgba8888');
      const customDuplicate = ImageFormatGroup.fromString('rgba8888');
      // Intentionally non-const to verify value equality when not identical.
      // ignore: prefer_const_constructors
      final predefinedMatch = ImageFormatGroup.fromString('yuv420');

      expect(custom.name, 'rgba8888');
      expect(custom, customDuplicate);
      expect(custom.hashCode, customDuplicate.hashCode);
      expect(predefinedMatch, ImageFormatGroup.yuv420);
      expect(predefinedMatch.hashCode, ImageFormatGroup.yuv420.hashCode);
      expect(custom, isNot(ImageFormatGroup.yuv420));
    });

    test('toString returns expected representation', () {
      expect(ImageFormatGroup.yuv420.toString(), 'ImageFormatGroup.yuv420');
      expect(const ImageFormatGroup.fromString('rgba8888').toString(), 'ImageFormatGroup.rgba8888');
    });
  });
}
