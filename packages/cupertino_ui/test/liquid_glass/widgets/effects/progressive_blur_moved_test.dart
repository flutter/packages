// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:cupertino_ui/src/liquid_glass/widgets/effects/progressive_blur.dart'
    show ProgressiveBlur, ProgressiveBlurDirection;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// Black fields of 12 logical pixels, like a checkerboard.
class _Checkerboard extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final black = Paint()..color = const Color(0xFF000000);
    for (var y = 0; y * 12 < size.height; y++) {
      for (int x = y % 2; x * 12 < size.width; x += 2) {
        canvas.drawRect(Rect.fromLTWH(x * 12, y * 12, 12, 12), black);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The width and height of the page, and where the strip is on it.
const double _length = 200;
const double _start = 70;
const double _end = 130;

/// The widget measures where it is when it paints. If an ancestor moves it without
/// repainting it, the blur stays aligned to the place where the widget was
/// (https://github.com/flutter/flutter/issues/197654). Every page transition does
/// that, so whatever the passes of the shader leave out or keep in the picture for
/// each other must not show then.
///
/// Needs shader image filters (`flutter test --enable-impeller`).
void main() {
  final bool shaderFilters = ui.ImageFilter.isShaderFilterSupported;

  Widget page(ProgressiveBlurDirection direction, {bool blurred = true}) {
    final bool vertical =
        direction == ProgressiveBlurDirection.topToBottom ||
        direction == ProgressiveBlurDirection.bottomToTop;
    return ColoredBox(
      color: const Color(0xFFFFFFFF),
      child: Stack(
        children: <Widget>[
          Positioned.fill(child: CustomPaint(painter: _Checkerboard())),
          if (blurred)
            Positioned.fromRect(
              rect: vertical
                  ? const Rect.fromLTRB(0, _start, _length, _end)
                  : const Rect.fromLTRB(_start, 0, _end, _length),
              child: ProgressiveBlur(direction: direction),
            ),
        ],
      ),
    );
  }

  Future<ByteData> capture(WidgetTester tester, GlobalKey root) async {
    final boundary = root.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final ui.Image image = (await tester.runAsync(
      () => boundary.toImage(pixelRatio: tester.view.devicePixelRatio),
    ))!;
    addTearDown(image.dispose);
    return (await tester.runAsync<ByteData?>(() => image.toByteData()))!;
  }

  // At 3x, the sigma is large enough for two passes per axis.
  for (final devicePixelRatio in <double>[1, 3]) {
    for (final ProgressiveBlurDirection direction in ProgressiveBlurDirection.values) {
      final bool vertical =
          direction == ProgressiveBlurDirection.topToBottom ||
          direction == ProgressiveBlurDirection.bottomToTop;

      Future<void> setUpView(WidgetTester tester) async {
        tester.view.devicePixelRatio = devicePixelRatio;
        tester.view.physicalSize = const Size.square(_length) * devicePixelRatio;
        addTearDown(tester.view.reset);
        await tester.runAsync(ProgressiveBlur.preload);
      }

      testWidgets(
        'blurs the whole strip after a page transition, ${direction.name} at ${devicePixelRatio}x',
        // TODO(pjkammer): Ensure this runs in CI once --enable-impeller is enabled.
        // See https://github.com/flutter/flutter/issues/197718.
        skip: !shaderFilters, // [intended] Needs shader image filters: run with --enable-impeller.
        (tester) async {
          await setUpView(tester);
          final GlobalKey root = GlobalKey();
          Widget app(Widget home) => RepaintBoundary(
            key: root,
            child: CupertinoApp(debugShowCheckedModeBanner: false, home: home),
          );

          await tester.pumpWidget(app(page(direction)));
          await tester.pumpAndSettle();
          final ByteData expected = await capture(tester, root);

          await tester.pumpWidget(const SizedBox());
          await tester.pumpWidget(app(const SizedBox()));
          tester
              .state<NavigatorState>(find.byType(Navigator))
              .push(
                CupertinoPageRoute<void>(
                  // Pages come in from the side, and dialogs from below. Either way,
                  // the page moves across the fade.
                  fullscreenDialog: !vertical,
                  builder: (BuildContext context) => page(direction),
                ),
              );
          await tester.pumpAndSettle();
          final ByteData actual = await capture(tester, root);

          var largest = 0;
          for (var i = 0; i < expected.lengthInBytes; i++) {
            largest = math.max(largest, (actual.getUint8(i) - expected.getUint8(i)).abs());
          }
          expect(largest, lessThanOrEqualTo(1));
        },
      );

      testWidgets(
        'shows nothing odd when it moves along the fade, ${direction.name} at ${devicePixelRatio}x',
        // TODO(pjkammer): Ensure this runs in CI once --enable-impeller is enabled.
        // See https://github.com/flutter/flutter/issues/197718.
        skip: !shaderFilters, // [intended] Needs shader image filters: run with --enable-impeller.
        (tester) async {
          await setUpView(tester);

          // Moves the page this far towards the sharp edge, and returns the pixels of the
          // strip that aren't in its old place any more.
          Future<List<int>> move(double distance, {required bool blurred}) async {
            final bool fromStart =
                direction == ProgressiveBlurDirection.topToBottom ||
                direction == ProgressiveBlurDirection.leftToRight;
            final double offset = fromStart ? distance : -distance;
            final GlobalKey root = GlobalKey();
            final Widget child = RepaintBoundary(child: page(direction, blurred: blurred));
            for (final by in <double>[0, offset]) {
              await tester.pumpWidget(
                Directionality(
                  textDirection: TextDirection.ltr,
                  child: RepaintBoundary(
                    key: root,
                    child: Transform.translate(
                      offset: vertical ? Offset(0, by) : Offset(by, 0),
                      child: child,
                    ),
                  ),
                ),
              );
            }
            final ByteData bytes = await capture(tester, root);
            final int length = (_length * devicePixelRatio).round();
            final double from = distance > 0 ? _end : _start + distance;
            final double to = distance > 0 ? _end + distance : math.min(_start, _end + distance);
            final pixels = <int>[];
            for (
              int i = (from * devicePixelRatio).round() + 1;
              i < to * devicePixelRatio - 1;
              i++
            ) {
              final int along = fromStart ? i : length - 1 - i;
              for (var line = 0; line < length; line++) {
                final int pixel = vertical ? along * length + line : line * length + along;
                pixels.add(bytes.getUint8(pixel * 4));
              }
            }
            return pixels;
          }

          // Past the sharp edge, the page has to stay as it is.
          final List<int> sharp = await move(40, blurred: false);
          final List<int> past = await move(40, blurred: true);
          var largest = 0;
          for (var i = 0; i < sharp.length; i++) {
            largest = math.max(largest, (past[i] - sharp[i]).abs());
          }
          expect(sharp.reduce(math.max) - sharp.reduce(math.min), 255);
          // SwiftShader, which renders this test, doesn't copy hard edges exactly.
          expect(largest, lessThanOrEqualTo(6));

          // Before the strong edge, the blur has to be as strong as it is there. It
          // turns the checkerboard grey. This is further away than the blur reaches.
          final List<int> before = await move(-70, blurred: true);
          expect(before.reduce(math.max) - before.reduce(math.min), lessThan(8));
        },
      );
    }
  }
}
