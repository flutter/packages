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

/// What is under the blur.
enum _Content {
  /// Lines of one pixel across the fade, like the separators of a list.
  hairlines,

  /// Bands of two pixels across the fade. Nothing gets denser than this.
  bands,

  /// Rows of dashes, like text on a page, which has detail in both directions.
  dashes,
}

class _ContentPainter extends CustomPainter {
  _ContentPainter(this.content, this.devicePixelRatio, {required this.rows});

  final _Content content;
  final double devicePixelRatio;

  /// Whether the lines are rows. Otherwise they are columns.
  final bool rows;

  @override
  void paint(Canvas canvas, Size size) {
    final black = Paint()..color = const Color(0xFF000000);
    const int length = _length;
    canvas.scale(1 / devicePixelRatio);
    void draw(int at, int width, [int from = 0, int? to]) {
      canvas.drawRect(
        rows
            ? Rect.fromLTRB(from * 1.0, at * 1.0, (to ?? length) * 1.0, (at + width) * 1.0)
            : Rect.fromLTRB(at * 1.0, from * 1.0, (at + width) * 1.0, (to ?? length) * 1.0),
        black,
      );
    }

    switch (content) {
      case _Content.hairlines:
        for (var at = 0; at < length; at += 66) {
          draw(at, 1);
        }
      case _Content.bands:
        for (var at = 0; at < length; at += 4) {
          draw(at, 2);
        }
      case _Content.dashes:
        final random = math.Random(7);
        for (var at = 6; at < length; at += 34) {
          for (int from = random.nextInt(60); from < length;) {
            final int to = from + 12 + random.nextInt(90);
            draw(at, 16, from, to);
            from = to + 12 + random.nextInt(40);
          }
        }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The width and height of the backdrop, in device pixels.
const int _length = 600;

const double _maxSigma = 18;
const double _falloff = 1.2;

/// The blur that [ProgressiveBlur] stands for, from every pixel of [page]: a
/// round gaussian at every pixel, with the sigma of that pixel.
///
/// The sigma stays the same across the fade. So the gaussian can be taken along
/// the fade first, and then across it.
class _Gaussian {
  _Gaussian(this.page, this.direction, this.strip, double devicePixelRatio)
    : maxSigma = _maxSigma * devicePixelRatio;

  final Uint8List page;
  final ProgressiveBlurDirection direction;
  final double strip;
  final double maxSigma;

  /// The pixels along the fade, for every line that was asked for.
  final Map<int, Float64List> _along = <int, Float64List>{};

  bool get _fadesAcrossRows =>
      direction == ProgressiveBlurDirection.topToBottom ||
      direction == ProgressiveBlurDirection.bottomToTop;

  /// The weights of the pixels around the one that is [depth] pixels away from the
  /// strong edge. Past five sigma, there is nothing left of them.
  Float64List _weights(int depth) {
    final double fade = math.max(0, 1 - (depth + 0.5) / strip);
    final double sigma = maxSigma * math.pow(fade, _falloff);
    return Float64List.fromList(<double>[
      1,
      for (var i = 1; i <= 5 * sigma; i++) math.exp(-i * i / (2 * sigma * sigma)),
    ]);
  }

  double _average(double Function(int at) pixel, int at, Float64List weights) {
    var sum = 0.0;
    var total = 0.0;
    final int first = math.max(0, at - weights.length + 1);
    final int last = math.min(_length - 1, at + weights.length - 1);
    for (var i = first; i <= last; i++) {
      final double weight = weights[(i - at).abs()];
      sum += weight * pixel(i);
      total += weight;
    }
    return sum / total;
  }

  /// The pixel that is [depth] pixels away from the strong edge, on [line].
  double at(int depth, int line) {
    return _average(
      (int line) {
        final Float64List along = _along[line] ??= Float64List.fromList(<double>[
          for (var depth = 0; depth < strip; depth++)
            _average((int depth) => sharp(depth, line), depth, _weights(depth)),
        ]);
        return along[depth];
      },
      line,
      _weights(depth),
    );
  }

  /// The index of a pixel of the backdrop.
  int index(int depth, int line) {
    final int along =
        direction == ProgressiveBlurDirection.topToBottom ||
            direction == ProgressiveBlurDirection.leftToRight
        ? depth
        : _length - 1 - depth;
    return (_fadesAcrossRows ? along * _length + line : line * _length + along) * 4;
  }

  double sharp(int depth, int line) => page[index(depth, line)].toDouble();
}

/// The blur has to come out as the gaussian it stands for, whatever fine detail
/// is under it. If it skips pixels, lines disappear or show through.
///
/// Needs shader image filters (`flutter test --enable-impeller`).
void main() {
  final bool shaderFilters = ui.ImageFilter.isShaderFilterSupported;

  Future<Uint8List> capture(
    WidgetTester tester,
    _Content content,
    ProgressiveBlurDirection direction, {
    double? strip,
  }) async {
    final double devicePixelRatio = tester.view.devicePixelRatio;
    final bool rows =
        direction == ProgressiveBlurDirection.topToBottom ||
        direction == ProgressiveBlurDirection.bottomToTop;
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
                    painter: _ContentPainter(content, devicePixelRatio, rows: rows),
                  ),
                ),
                if (strip != null)
                  Align(
                    alignment: switch (direction) {
                      ProgressiveBlurDirection.topToBottom => Alignment.topCenter,
                      ProgressiveBlurDirection.bottomToTop => Alignment.bottomCenter,
                      ProgressiveBlurDirection.leftToRight => Alignment.centerLeft,
                      ProgressiveBlurDirection.rightToLeft => Alignment.centerRight,
                    },
                    child: SizedBox(
                      width: rows ? double.infinity : strip,
                      height: rows ? strip : double.infinity,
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
    final ui.Image image = (await tester.runAsync(
      () => boundary.toImage(pixelRatio: devicePixelRatio),
    ))!;
    addTearDown(image.dispose);
    final ByteData bytes = (await tester.runAsync<ByteData?>(() => image.toByteData()))!;
    return bytes.buffer.asUint8List();
  }

  // How long the strip is, and how far the blur may be off, in grey levels: on
  // average (the root of the mean square) and anywhere. Both passes round to
  // whole levels.
  const cases = <(_Content, double, double, double)>[
    (_Content.hairlines, 100, 0.5, 1.5),
    (_Content.bands, 100, 0.75, 3),
    // The shorter the strip, the faster the sigma changes.
    (_Content.dashes, 56, 0.5, 2),
  ];

  for (final (_Content content, double strip, double average, double most) in cases) {
    for (final devicePixelRatio in <double>[1, 2, 2.75, 3]) {
      for (final ProgressiveBlurDirection direction in ProgressiveBlurDirection.values) {
        testWidgets(
          'blurs ${content.name} like a gaussian, ${direction.name} at ${devicePixelRatio}x',
          // TODO(pjkammer): Ensure this runs in CI once --enable-impeller is enabled.
          // See https://github.com/flutter/flutter/issues/197718.
          skip:
              !shaderFilters, // [intended] Needs shader image filters: run with --enable-impeller.
          (tester) async {
            tester.view.devicePixelRatio = devicePixelRatio;
            tester.view.physicalSize = const Size(_length * 1.0, _length * 1.0);
            addTearDown(tester.view.reset);
            await tester.runAsync(ProgressiveBlur.preload);

            final Uint8List page = await capture(tester, content, direction);
            final Uint8List blurred = await capture(tester, content, direction, strip: strip);
            final gaussian = _Gaussian(page, direction, strip * devicePixelRatio, devicePixelRatio);

            var squares = 0.0;
            var largest = 0.0;
            var count = 0;
            final int end = (strip * devicePixelRatio).floor();
            // At one end of the lines and in the middle of them.
            for (final line in <int>[0, 1, 7, 290, 301, 313]) {
              for (var depth = 0; depth < end; depth++) {
                final double difference =
                    (blurred[gaussian.index(depth, line)] - gaussian.at(depth, line)).abs();
                squares += difference * difference;
                largest = math.max(largest, difference);
                count++;
              }
            }
            expect(math.sqrt(squares / count), lessThan(average));
            expect(largest, lessThan(most));
          },
        );
      }
    }
  }
}
