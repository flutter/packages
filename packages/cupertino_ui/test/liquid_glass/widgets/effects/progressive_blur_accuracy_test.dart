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

/// Lines across the fade axis, in device pixels.
typedef _Lines = ({int spacing, int width});

class _LinesPainter extends CustomPainter {
  _LinesPainter(this.lines, this.devicePixelRatio, {required this.vertical});

  final _Lines lines;
  final double devicePixelRatio;
  final bool vertical;

  @override
  void paint(Canvas canvas, Size size) {
    final black = Paint()..color = const Color(0xFF000000);
    final double end = (vertical ? size.height : size.width) * devicePixelRatio;
    canvas.scale(1 / devicePixelRatio);
    for (var at = 0; at < end; at += lines.spacing) {
      canvas.drawRect(
        vertical
            ? Rect.fromLTWH(0, at.toDouble(), 10000, lines.width.toDouble())
            : Rect.fromLTWH(at.toDouble(), 0, lines.width.toDouble(), 10000),
        black,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

const double _maxSigma = 18;
const double _falloff = 1.2;

/// The gaussian blur of [_Lines] at every device pixel of the fade axis, from
/// every pixel of the backdrop. It is strong at 0 and sharp from [strip] on.
List<double> _gaussian(_Lines lines, int length, double strip, double devicePixelRatio) {
  double content(int at) => at % lines.spacing < lines.width ? 0 : 255;
  return <double>[
    for (var at = 0; at < length; at++)
      () {
        final double fade = math.max(0, 1 - (at + 0.5) / strip);
        final double sigma = _maxSigma * devicePixelRatio * math.pow(fade, _falloff);
        if (sigma < 0.5) {
          return content(at);
        }
        final int reach = (3 * sigma).round();
        var sum = 0.0;
        var weights = 0.0;
        for (int i = math.max(0, at - reach); i <= math.min(length - 1, at + reach); i++) {
          final double weight = math.exp(-(i - at) * (i - at) / (2 * sigma * sigma));
          sum += weight * content(i);
          weights += weight;
        }
        return sum / weights;
      }(),
  ];
}

/// The blur has to come out as the gaussian it stands for, whatever fine lines
/// it is over. Where a tap skips pixels, lines disappear or show through.
///
/// Needs shader image filters (`flutter test --enable-impeller`).
void main() {
  final bool shaderFilters = ui.ImageFilter.isShaderFilterSupported;

  // How far the blur may be off, in grey levels, on average (the root of the
  // mean square) and anywhere. Two passes that each round to whole levels are
  // about half a level off on average.
  const cases = <(String, _Lines, double, double)>[
    // The separators and borders of a list.
    ('hairlines', (spacing: 66, width: 1), 1, 6),
    // Nothing gets denser than this. It is what taps on a grid can't handle.
    ('bands', (spacing: 4, width: 2), 1.5, 14),
  ];

  for (final (String name, _Lines lines, double average, double most) in cases) {
    for (final dpr in <double>[1, 2, 2.75, 3]) {
      for (final (ProgressiveBlurDirection direction, bool vertical)
          in const <(ProgressiveBlurDirection, bool)>[
            (ProgressiveBlurDirection.topToBottom, true),
            (ProgressiveBlurDirection.leftToRight, false),
          ]) {
        testWidgets(
          'blurs $name like a gaussian, ${direction.name} at ${dpr}x',
          // TODO(pjkammer): Ensure this runs in CI once --enable-impeller is enabled.
          // See https://github.com/flutter/flutter/issues/197718.
          skip:
              !shaderFilters, // [intended] Needs shader image filters: run with --enable-impeller.
          (tester) async {
            const length = 600;
            const strip = 100.0;
            tester.view.devicePixelRatio = dpr;
            tester.view.physicalSize = const Size(600, 600);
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
                    child: Stack(
                      children: <Widget>[
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _LinesPainter(lines, dpr, vertical: vertical),
                          ),
                        ),
                        Positioned(
                          left: 0,
                          top: 0,
                          right: vertical ? 0 : null,
                          bottom: vertical ? null : 0,
                          width: vertical ? null : strip,
                          height: vertical ? strip : null,
                          child: ProgressiveBlur(direction: direction),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
            await tester.pumpAndSettle();

            final boundary = root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
            final ui.Image image = (await tester.runAsync(
              () => boundary.toImage(pixelRatio: dpr),
            ))!;
            addTearDown(image.dispose);
            final ByteData bytes = (await tester.runAsync<ByteData?>(() => image.toByteData()))!;

            final List<double> expected = _gaussian(lines, length, strip * dpr, dpr);
            var squares = 0.0;
            var largest = 0.0;
            final int end = (strip * dpr).floor();
            for (var at = 0; at < end; at++) {
              final int pixel = vertical ? at * length + length ~/ 2 : length ~/ 2 * length + at;
              final double difference = (bytes.getUint8(pixel * 4) - expected[at]).abs();
              squares += difference * difference;
              largest = math.max(largest, difference);
            }
            expect(math.sqrt(squares / end), lessThan(average));
            expect(largest, lessThan(most));
          },
        );
      }
    }
  }
}
