// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:camera_platform_interface/src/types/image_file_format.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('$ImageFileFormat tests', () {
    test('predefined constants expose expected names', () {
      expect(ImageFileFormat.jpeg.name, 'jpeg');
      expect(ImageFileFormat.heif.name, 'heif');
    });

    test('knownValues contains all predefined constants', () {
      expect(ImageFileFormat.knownValues, <ImageFileFormat>[
        ImageFileFormat.jpeg,
        ImageFileFormat.heif,
      ]);
    });

    test('fromString creates instances with value equality', () {
      const custom = ImageFileFormat.fromString('dng');
      // Intentionally non-const to verify value equality when not identical.
      // ignore: prefer_const_constructors
      final predefinedMatch = ImageFileFormat.fromString('jpeg');

      expect(custom.name, 'dng');
      expect(custom.toString(), 'ImageFileFormat.dng');
      expect(predefinedMatch, ImageFileFormat.jpeg);
      expect(predefinedMatch.hashCode, ImageFileFormat.jpeg.hashCode);
      expect(custom, isNot(ImageFileFormat.jpeg));
    });
  });
}
