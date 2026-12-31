// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker_platform_interface/src/types/types.dart';

void main() {
  group('VideoOptions', () {
    test('createAndValidate does not throw for null maxDuration', () {
      expect(() => VideoOptions.createAndValidate(), returnsNormally);
    });

    test('createAndValidate does not throw for valid positive maxDuration', () {
      expect(
        () => VideoOptions.createAndValidate(maxDuration: const Duration(seconds: 10)),
        returnsNormally,
      );
    });

    test('createAndValidate throws for zero maxDuration', () {
      final Matcher throwsDurationArgumentError = throwsA(
        isA<ArgumentError>()
            .having((ArgumentError error) => error.name, 'name', 'maxDuration')
            .having(
              (ArgumentError error) => error.message,
              'message',
              'must be greater than zero.',
            ),
      );

      expect(
        () => VideoOptions.createAndValidate(maxDuration: Duration.zero),
        throwsDurationArgumentError,
      );
    });

    test('createAndValidate throws for negative maxDuration', () {
      final Matcher throwsDurationArgumentError = throwsA(
        isA<ArgumentError>()
            .having((ArgumentError error) => error.name, 'name', 'maxDuration')
            .having(
              (ArgumentError error) => error.message,
              'message',
              'must be greater than zero.',
            ),
      );

      expect(
        () => VideoOptions.createAndValidate(maxDuration: const Duration(seconds: -1)),
        throwsDurationArgumentError,
      );
    });
  });
}
