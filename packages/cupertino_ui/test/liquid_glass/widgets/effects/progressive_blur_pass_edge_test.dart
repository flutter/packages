// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cupertino_ui/src/liquid_glass/widgets/effects/progressive_blur.dart'
    show ProgressiveBlur, ProgressiveBlurDirection;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// Black and white bands, two device pixels each.
class _RowPainter extends CustomPainter {
  _RowPainter(this.devicePixelRatio);

  final double devicePixelRatio;

  @override
  void paint(Canvas canvas, Size size) {
    final black = Paint()..color = const Color(0xFF000000);
    for (double y = 0; y < size.height; y += 4 / devicePixelRatio) {
      canvas.drawRect(Rect.fromLTWH(0, y, size.width, 2 / devicePixelRatio), black);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The engine hands the second blur pass the result of the first with a
/// transparent border of one pixel around it. A strip that touches the edge of
/// the backdrop must not count that border as content: the blur turns
/// translucent towards the edge, and the sharp rows show through it.
///
/// Needs shader image filters (`flutter test --enable-impeller`).
void main() {
  final bool shaderFilters = ui.ImageFilter.isShaderFilterSupported;

  // 2.75 is the density of many Android phones, and not a power of two or a
  // whole number, so transforms that are scaled by it and back are not exact.
  for (final (ProgressiveBlurDirection direction, double dpr)
      in <(ProgressiveBlurDirection, double)>[
        for (final direction in ProgressiveBlurDirection.values) ...[
          (direction, 1),
          (direction, 2.75),
        ],
      ]) {
    testWidgets(
      'rows are blurred away up to the edge of the backdrop, ${direction.name} at ${dpr}x',
      // TODO(pjkammer): Ensure this runs in CI once --enable-impeller is enabled.
      // See https://github.com/flutter/flutter/issues/197718.
      skip: !shaderFilters, // [intended] Needs shader image filters: run with --enable-impeller.
      (tester) async {
        tester.view.devicePixelRatio = dpr;
        tester.view.physicalSize = const Size(300, 300);
        addTearDown(tester.view.reset);
        await tester.runAsync(ProgressiveBlur.preload);

        final GlobalKey root = GlobalKey();
        final bool vertical =
            direction == ProgressiveBlurDirection.topToBottom ||
            direction == ProgressiveBlurDirection.bottomToTop;
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: RepaintBoundary(
              key: root,
              child: ColoredBox(
                color: const Color(0xFFFFFFFF),
                child: Stack(
                  children: [
                    Positioned.fill(child: CustomPaint(painter: _RowPainter(dpr))),
                    Align(
                      alignment: switch (direction) {
                        ProgressiveBlurDirection.topToBottom => Alignment.topCenter,
                        ProgressiveBlurDirection.bottomToTop => Alignment.bottomCenter,
                        ProgressiveBlurDirection.leftToRight => Alignment.centerLeft,
                        ProgressiveBlurDirection.rightToLeft => Alignment.centerRight,
                      },
                      child: SizedBox(
                        width: vertical ? 300 / dpr : 100 / dpr,
                        height: vertical ? 100 / dpr : 300 / dpr,
                        child: ProgressiveBlur(direction: direction),
                      ),
                    ),
                  ],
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
        int red(int x, int y) => bytes.getUint8((y * 300 + x) * 4);

        // Where the blur is strongest and the strip meets the top or bottom
        // edge of the backdrop, neighbouring rows have to come out alike.
        final (int x, List<int> rows) = switch (direction) {
          ProgressiveBlurDirection.topToBottom => (150, [0, 1, 2, 3, 4, 5]),
          ProgressiveBlurDirection.bottomToTop => (150, [294, 295, 296, 297, 298, 299]),
          ProgressiveBlurDirection.leftToRight => (3, [0, 1, 2, 3, 296, 297, 298, 299]),
          ProgressiveBlurDirection.rightToLeft => (296, [0, 1, 2, 3, 296, 297, 298, 299]),
        };
        var ripple = 0;
        for (final y in rows) {
          final int other = y < 150 ? y + 1 : y - 1;
          ripple = math.max(ripple, (red(x, y) - red(x, other)).abs());
        }
        expect(
          ripple,
          lessThanOrEqualTo(2),
          reason: 'rows at the edge: ${[for (final y in rows) red(x, y)]}',
        );
      },
    );
  }

  // Not every driver places a tap exactly. SwiftShader, which renders this test,
  // rounds its position, and the larger the texture is, the coarser. So on a tall
  // screen, a tap in the middle of the first row can blend in some of the
  // transparent border next to it.
  for (final ProgressiveBlurDirection direction in ProgressiveBlurDirection.values) {
    testWidgets(
      'a white page stays white up to the edge of a large backdrop, ${direction.name}',
      // TODO(pjkammer): Ensure this runs in CI once --enable-impeller is enabled.
      // See https://github.com/flutter/flutter/issues/197718.
      skip: !shaderFilters, // [intended] Needs shader image filters: run with --enable-impeller.
      (tester) async {
        final bool vertical =
            direction == ProgressiveBlurDirection.topToBottom ||
            direction == ProgressiveBlurDirection.bottomToTop;
        final size = vertical ? const Size(100, 2700) : const Size(2700, 100);
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.reset);
        await tester.runAsync(ProgressiveBlur.preload);

        final GlobalKey root = GlobalKey();
        await tester.pumpWidget(
          RepaintBoundary(
            key: root,
            child: ColoredBox(
              color: const Color(0xFFFFFFFF),
              child: ProgressiveBlur(direction: direction),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final boundary = root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final ui.Image image = (await tester.runAsync(boundary.toImage))!;
        addTearDown(image.dispose);
        final ByteData bytes = (await tester.runAsync<ByteData?>(() => image.toByteData()))!;

        final int darkest = bytes.buffer.asUint8List().reduce(math.min);
        // Both passes may round by a level.
        expect(darkest, greaterThanOrEqualTo(253));
      },
    );
  }
}
