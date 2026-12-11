// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/src/types/types.dart';

void main() {
  group('ImageOptions', () {
    test('createAndValidate does not throw for valid values', () {
      expect(
        () => ImageOptions.createAndValidate(
          maxWidth: 100,
          maxHeight: 100,
          imageQuality: 50,
          requestFullMetadata: false,
        ),
        returnsNormally,
      );
    });

    test('createAndValidate does not throw for boundary values', () {
      expect(
        () => ImageOptions.createAndValidate(maxWidth: 0, maxHeight: 0, imageQuality: 0),
        returnsNormally,
      );
      expect(() => ImageOptions.createAndValidate(imageQuality: 100), returnsNormally);
    });

    test('createAndValidate throws for negative maxWidth', () {
      expect(() => ImageOptions.createAndValidate(maxWidth: -1), throwsArgumentError);
    });

    test('createAndValidate throws for negative maxHeight', () {
      expect(() => ImageOptions.createAndValidate(maxHeight: -1), throwsArgumentError);
    });

    test('createAndValidate throws for negative imageQuality', () {
      expect(() => ImageOptions.createAndValidate(imageQuality: -1), throwsArgumentError);
    });

    test('createAndValidate throws for imageQuality greater than 100', () {
      expect(() => ImageOptions.createAndValidate(imageQuality: 101), throwsArgumentError);
    });
  });
}
