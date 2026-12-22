// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// Guards the reach of the premium shader's rim refraction.
//
// At the rim the surface normal is nearly horizontal, and the displacement
// `refract()` returns grows with the glass's thickness, not with its shape. On
// a pill a few dozen pixels tall it reached past the opposite edge, and any
// text sitting there came through as rainbow noise along the rim once the
// chromatic dispersion split it. The render shader holds the reach to half the
// matte's shorter side.
//
// Source-level on purpose, like frost_early_out_test.dart: `flutter test`
// renders through Skia, so the premium shader never runs and no widget or
// golden test can see the rim.

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

void main() {
  test('the render shader caps the displacement before sampling', () {
    final String source = File(
      'lib/src/third_party/liquid_glass_renderer/shaders/liquid_glass_render.frag',
    ).readAsStringSync();

    final int cap = source.indexOf('float maxReach = 0.5 * min(uGeometrySize.x, uGeometrySize.y);');
    final int scale = source.indexOf('displacement *= uOpticalProps.w;');
    final int firstSample = source.indexOf('screenUV + displacement * invTexSize');

    expect(cap, isNonNegative, reason: 'The reach cap is gone.');
    expect(scale, isNonNegative);
    expect(firstSample, isNonNegative);
    // After the pixel-ratio scale, which is what makes it physical pixels like
    // uGeometrySize, and before anything samples with it.
    expect(cap, greaterThan(scale));
    expect(cap, lessThan(firstSample));
    expect(source, contains('displacement *= maxReach / reach;'));
  }, skip: isBrowser); // No file i/o on web.

  test('uncapped, a pill rim reaches past its own far side', () {
    // Why the guard exists, in numbers: the app-level optics that showed the
    // artefact — thickness 30, refractive index 1.59, a 2× display — on a pill
    // 36 logical pixels tall.
    const dpr = 2.0;
    const double thickness = 30.0 * dpr / 3.0; // uThickness in physical pixels
    const double baseHeight = thickness * 8.0;
    const index = 1.59;
    const double pillHeight = 36.0 * dpr;

    // A normal tilted 80° at the last row inside the rim.
    const double tilt = 80 * math.pi / 180;
    final List<double> normal = [math.sin(tilt), 0.0, math.cos(tilt)];
    const double eta = 1 / index;
    // refract(I = (0,0,-1), N, eta)
    final double cosI = normal[2];
    final double k = 1 - eta * eta * (1 - cosI * cosI);
    final List<double> t = [
      -eta * 0 - (eta * -cosI + math.sqrt(k)) * normal[0],
      0.0,
      -eta - (eta * -cosI + math.sqrt(k)) * normal[2],
    ];
    final double reach = t[0].abs() * baseHeight / t[2].abs();

    expect(reach, greaterThan(pillHeight));
    expect(math.min(reach, 0.5 * pillHeight), lessThanOrEqualTo(pillHeight / 2));
  });
}
