// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:ui' as ui;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_test/flutter_test.dart';

// The glass shaders declared in the pubspec, with the number of float uniforms
// and samplers each one declares. The widgets that drive these shaders set
// their uniforms by index, so a change to either count breaks those widgets.
const Map<String, ({int floats, int samplers})> _shaders = <String, ({int floats, int samplers})>{
  // The package's own tests see its assets under the bare key.
  'lib/src/liquid_glass/shaders/interactive_indicator.frag': (floats: 34, samplers: 1),
  'lib/src/liquid_glass/shaders/lightweight_glass.frag': (floats: 35, samplers: 1),
};

Future<ui.Image> _createImage() async {
  final recorder = ui.PictureRecorder();
  ui.Canvas(recorder).drawRect(const ui.Rect.fromLTWH(0, 0, 1, 1), ui.Paint());
  final ui.Picture picture = recorder.endRecording();
  try {
    return await picture.toImage(1, 1);
  } finally {
    picture.dispose();
  }
}

void main() {
  for (final MapEntry<String, ({int floats, int samplers})> entry in _shaders.entries) {
    final String key = entry.key;
    final (:int floats, :int samplers) = entry.value;

    group(key, () {
      ui.FragmentShader? shader;

      setUp(() async {
        final ui.FragmentProgram program = await ui.FragmentProgram.fromAsset(key);
        shader = program.fragmentShader();
      });

      tearDown(() {
        shader?.dispose();
        shader = null;
      });

      test('is declared in the pubspec and loads', () {
        expect(shader!.debugDisposed, isFalse);
      });

      test('declares $floats float uniforms', () {
        shader!.setFloat(floats - 1, 0);
        expect(() => shader!.setFloat(floats, 0), throwsRangeError);
      });

      test('declares $samplers sampler', () async {
        final ui.Image image = await _createImage();
        addTearDown(image.dispose);

        shader!.setImageSampler(samplers - 1, image);
        // The engine reports an out-of-range sampler index with a message,
        // not a RangeError.
        expect(
          () => shader!.setImageSampler(samplers, image),
          throwsA(
            predicate<Object>(
              (Object error) => '$error'.contains('out of bounds'),
              'an out-of-bounds sampler index error',
            ),
          ),
        );
      });
    }, skip: kIsWeb); // [intended] Web tests don't bundle compiled shaders.
  }
}
