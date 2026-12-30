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
    canvas.clipRect(Offset.zero & size);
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

/// The length of the page along the fade, in device pixels.
const int _length = 600;

/// The blur that [ProgressiveBlur] stands for, from every pixel of [page]: a
/// round gaussian at every pixel, with the sigma of that pixel.
///
/// The sigma stays the same across the fade. So the gaussian can be taken along
/// the fade first, and then across it. The ends of the page work like mirrors, as
/// they do for `ImageFilter.blur` in a backdrop filter.
class _Gaussian {
  _Gaussian(
    this.page,
    this.direction, {
    required this.width,
    required this.start,
    required this.strip,
    required this.maxSigma,
    required this.falloff,
  });

  final Uint8List page;
  final ProgressiveBlurDirection direction;

  /// The width of the page across the fade.
  final int width;

  /// How far the strong edge is away from the end of the page that it faces.
  final int start;

  /// How long the fade is.
  final double strip;

  final double maxSigma;
  final double falloff;

  /// The pixels along the fade, for every line that was asked for.
  final Map<int, Float64List> _along = <int, Float64List>{};

  bool get _fadesAcrossRows =>
      direction == ProgressiveBlurDirection.topToBottom ||
      direction == ProgressiveBlurDirection.bottomToTop;

  /// The weights of the pixels around the one that is [depth] pixels away from the
  /// strong edge. Past five sigma, there is nothing left of them.
  Float64List _weights(int depth) {
    final double fade = math.max(0, 1 - (depth + 0.5) / strip);
    final double sigma = maxSigma * math.pow(fade, falloff);
    return Float64List.fromList(<double>[
      1,
      for (var i = 1; i <= 5 * sigma; i++) math.exp(-i * i / (2 * sigma * sigma)),
    ]);
  }

  double _average(double Function(int at) pixel, int at, int length, Float64List weights) {
    var sum = 0.0;
    var total = 0.0;
    for (int i = 1 - weights.length; i < weights.length; i++) {
      int mirrored = (at + i) % (2 * length);
      mirrored = mirrored < length ? mirrored : 2 * length - 1 - mirrored;
      sum += weights[i.abs()] * pixel(mirrored);
      total += weights[i.abs()];
    }
    return sum / total;
  }

  /// The pixel that is [depth] pixels away from the strong edge, on [line].
  double at(int depth, int line) {
    return _average(
      (int line) {
        final Float64List along = _along[line] ??= Float64List.fromList(<double>[
          for (var depth = 0; depth < strip; depth++)
            _average(
              (int at) => page[_index(at, line)].toDouble(),
              start + depth,
              _length,
              _weights(depth),
            ),
        ]);
        return along[depth];
      },
      line,
      width,
      _weights(depth),
    );
  }

  /// Where the pixel that is [depth] pixels away from the strong edge is in the
  /// bytes of an image.
  int index(int depth, int line) => _index(start + depth, line);

  int _index(int at, int line) {
    final int along =
        direction == ProgressiveBlurDirection.topToBottom ||
            direction == ProgressiveBlurDirection.leftToRight
        ? at
        : _length - 1 - at;
    return (_fadesAcrossRows ? along * width + line : line * _length + along) * 4;
  }
}

/// A strip with the blur in it, in logical pixels.
class _Strip {
  const _Strip(
    this.length, {
    this.start = 0,
    this.visible,
    this.margin = 0,
    this.width = 600,
    this.maxSigma = 18,
    this.falloff = 1.2,
  });

  /// How long the fade is.
  final double length;

  /// How far the strong edge is away from the end of the page that it faces.
  final double start;

  /// If this isn't null, the strip begins this far before the other end of the page,
  /// like a sheet that comes in, and the rest of it is beyond that.
  final double? visible;

  /// How far the strip is away from the other two sides of the page.
  final double margin;

  /// The width of the page across the fade, in device pixels.
  final int width;

  final double maxSigma;
  final double falloff;

  @override
  String toString() => <String>[
    '$length long',
    if (start != 0) '$start from the end',
    if (visible != null) '$visible visible',
    if (margin > 0) '$margin from the sides',
    if (width < 600) 'page $width px wide',
    if (maxSigma != 18) 'sigma $maxSigma',
    if (falloff != 1.2) 'falloff $falloff',
  ].join(', ');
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
    Widget? strip,
  }) async {
    final bool rows =
        direction == ProgressiveBlurDirection.topToBottom ||
        direction == ProgressiveBlurDirection.bottomToTop;
    final double devicePixelRatio = tester.view.devicePixelRatio;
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
                ?strip,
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

  // How far the blur may be off, in grey levels: on average (the root of the mean
  // square) and anywhere. Each of the four passes rounds to whole levels. And at
  // hard edges in the sharp end, it shows that SwiftShader, which renders these
  // tests, also rounds the positions where they read.
  const cases = <(_Content, _Strip, double, double)>[
    (_Content.hairlines, _Strip(100), 0.5, 1.5),
    (_Content.bands, _Strip(100), 0.75, 4),
    // The shorter the strip, the faster the sigma changes.
    (_Content.dashes, _Strip(56), 0.5, 2.5),
    // Not at an end of the page, and next to content that isn't blurred.
    (_Content.dashes, _Strip(80, start: 24, margin: 30), 0.5, 2.5),
    // Partly beyond one or the other end of the page.
    (_Content.dashes, _Strip(100, start: -40), 0.5, 2.5),
    (_Content.dashes, _Strip(100, visible: 32), 0.5, 2.5),
    // At 3x, these don't have enough room for two passes along each axis. The last
    // page is even narrower than the largest sigma.
    (_Content.dashes, _Strip(20, maxSigma: 28), 0.5, 4),
    (_Content.dashes, _Strip(100, width: 165), 0.5, 2.5),
    (_Content.dashes, _Strip(100, width: 45), 0.5, 2.5),
    // At 2x, the blur is almost strong enough for two passes along each axis.
    (_Content.dashes, _Strip(100, maxSigma: 11), 0.5, 2.5),
    // At 3x, the strong part ends in the middle of a pixel that the second pass reads.
    (_Content.dashes, _Strip(78, maxSigma: 16, falloff: 1), 0.5, 3),
  ];

  for (final (_Content content, _Strip strip, double average, double most) in cases) {
    for (final devicePixelRatio in <double>[1, 2, 2.75, 3]) {
      for (final ProgressiveBlurDirection direction in ProgressiveBlurDirection.values) {
        testWidgets(
          'blurs ${content.name} like a gaussian, ${direction.name} at ${devicePixelRatio}x, $strip',
          // TODO(pjkammer): Ensure this runs in CI once --enable-impeller is enabled.
          // See https://github.com/flutter/flutter/issues/197718.
          skip:
              !shaderFilters, // [intended] Needs shader image filters: run with --enable-impeller.
          (tester) async {
            final bool rows =
                direction == ProgressiveBlurDirection.topToBottom ||
                direction == ProgressiveBlurDirection.bottomToTop;
            final bool fromStart =
                direction == ProgressiveBlurDirection.topToBottom ||
                direction == ProgressiveBlurDirection.leftToRight;
            tester.view.devicePixelRatio = devicePixelRatio;
            tester.view.physicalSize = Size(
              rows ? strip.width * 1.0 : _length * 1.0,
              rows ? _length * 1.0 : strip.width * 1.0,
            );
            addTearDown(tester.view.reset);
            await tester.runAsync(ProgressiveBlur.preload);

            final double page = _length / devicePixelRatio;
            final double start = strip.visible == null ? strip.start : page - strip.visible!;
            final double from = fromStart ? start : page - start - strip.length;
            final double side = strip.width / devicePixelRatio - strip.margin;
            final Uint8List sharp = await capture(tester, content, direction);
            final Uint8List blurred = await capture(
              tester,
              content,
              direction,
              strip: Positioned.fromRect(
                rect: rows
                    ? Rect.fromLTRB(strip.margin, from, side, from + strip.length)
                    : Rect.fromLTRB(from, strip.margin, from + strip.length, side),
                child: ProgressiveBlur(
                  direction: direction,
                  maxSigma: strip.maxSigma,
                  falloff: strip.falloff,
                ),
              ),
            );
            final gaussian = _Gaussian(
              sharp,
              direction,
              width: strip.width,
              start: (start * devicePixelRatio).round(),
              strip: strip.length * devicePixelRatio,
              maxSigma: strip.maxSigma * devicePixelRatio,
              falloff: strip.falloff,
            );

            var squares = 0.0;
            var largest = 0.0;
            var count = 0;
            final int end = math.min(
              (strip.length * devicePixelRatio).floor(),
              _length - gaussian.start,
            );
            // At both ends of the lines and in the middle of them.
            final int first = (strip.margin * devicePixelRatio).ceil();
            final int last = strip.width - 1 - first;
            final int middle = strip.width ~/ 2;
            for (final line in <int>[
              first,
              first + 1,
              first + 7,
              middle - 10,
              middle + 1,
              middle + 13,
              last - 7,
              last,
            ]) {
              for (int depth = math.max(0, -gaussian.start); depth < end; depth++) {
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
