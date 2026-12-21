// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cupertino_ui/src/liquid_glass/widgets/effects/progressive_blur.dart'
    show ProgressiveBlur, ProgressiveBlurDirection;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Black bars, 4 logical px wide, with nothing painted between them.
class _BarPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final black = Paint()..color = const Color(0xFF000000);
    for (double x = 0; x < size.width; x += 8) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 4, size.height), black);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// A clip with [Clip.antiAliasWithSaveLayer] gives its children a layer that
/// starts out transparent. The blurred copy of sparse content such as text is
/// translucent there, so it has to replace the sharp content instead of being
/// drawn over it.
///
/// With `--enable-impeller` this runs the shader path; on the default test
/// backend the same expectations hold for the uniform-blur fallback.
void main() {
  for (final (ProgressiveBlurDirection direction, double dpr)
      in <(ProgressiveBlurDirection, double)>[
        (ProgressiveBlurDirection.topToBottom, 2),
        (ProgressiveBlurDirection.bottomToTop, 2),
        (ProgressiveBlurDirection.topToBottom, 2.75),
        (ProgressiveBlurDirection.bottomToTop, 2.75),
      ]) {
    testWidgets(
      'replaces the content of a transparent layer, ${direction.name} at ${dpr}x',
      (tester) async {
        tester.view.devicePixelRatio = dpr;
        tester.view.physicalSize = const Size(400, 300) * dpr;
        addTearDown(tester.view.reset);
        await tester.runAsync(ProgressiveBlur.preload);

        final GlobalKey root = GlobalKey();
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: RepaintBoundary(
              key: root,
              child: ColoredBox(
                color: const Color(0xFFFFFFFF),
                child: ClipRect(
                  clipBehavior: Clip.antiAliasWithSaveLayer,
                  child: Stack(
                    children: <Widget>[
                      Positioned.fill(child: CustomPaint(painter: _BarPainter())),
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 100,
                        height: 120,
                        child: ProgressiveBlur(direction: direction),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final boundary = root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final ui.Image image = (await tester.runAsync(() => boundary.toImage(pixelRatio: dpr)))!;
        addTearDown(image.dispose);
        final ByteData bytes = (await tester.runAsync<ByteData?>(() => image.toByteData()))!;

        // Darkest and brightest red value over the middle half of a row.
        (int, int) row(double y) {
          var lo = 255;
          var hi = 0;
          for (int x = image.width ~/ 4; x < image.width * 3 ~/ 4; x++) {
            final int v = bytes.getUint8(((y * dpr).round() * image.width + x) * 4);
            if (v < lo) {
              lo = v;
            }
            if (v > hi) {
              hi = v;
            }
          }
          return (lo, hi);
        }

        final (int, int) strong = direction == ProgressiveBlurDirection.topToBottom
            ? row(110)
            : row(210);
        expect(strong.$1, greaterThan(90), reason: 'the sharp bars show through');
        expect(strong.$2, lessThan(165), reason: 'the gaps stayed sharp');
        // Outside the strip nothing changes.
        expect(row(60), (0, 255));
        expect(row(260), (0, 255));
      },
      skip: kIsWeb, // [intended] Reads back pixels, which web tests can't do reliably.
    );
  }
}
