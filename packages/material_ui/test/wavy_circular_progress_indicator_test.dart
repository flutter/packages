// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// What a wavy [CircularProgressIndicator] with the default colors passes to
/// the canvas.
typedef _PaintedIndicator = ({
  /// The path of the track, or null if the track isn't drawn as a path.
  Path? track,

  /// The path of the active indicator, or null if it isn't drawn as a path.
  Path? activeIndicator,

  /// The radius of the dot that the track is drawn as, or null if it isn't
  /// drawn as a dot.
  double? trackDotRadius,

  /// The radius of the dot that the active indicator is drawn as, or null if it
  /// isn't drawn as a dot.
  double? activeIndicatorDotRadius,

  /// The rotation of the canvas, in radians.
  double rotation,
});

void main() {
  // The wavy shape is only applied in Material 3 Expressive.
  final theme = ThemeData(
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      variant: StyleVariant.material3Expressive,
    ),
  );
  final Finder indicator = find.byType(CircularProgressIndicator);
  final Finder customPaint = find.descendant(of: indicator, matching: find.byType(CustomPaint));

  const wavy = ProgressIndicatorShape.wavy();
  const Widget halfIndicator = CircularProgressIndicator(value: 0.5, shape: wavy);

  // The default indicator is 48 pixels wide with a stroke of 4 pixels, which
  // puts the center line of its ring 22 pixels away from its center.
  const defaultCenter = Offset(24, 24);
  const defaultRadius = 22.0;
  const double defaultRingLength = 2 * math.pi * defaultRadius;

  // The default ring is drawn with 9 wave cycles.
  const double defaultWavelength = defaultRingLength / 9;

  Widget buildApp(Widget child) {
    return MaterialApp(
      theme: theme,
      home: Center(child: child),
    );
  }

  // The drawPath and drawCircle calls of the indicator, in order.
  List<(Symbol, List<dynamic>)> paintedDrawCalls(WidgetTester tester) {
    final calls = <(Symbol, List<dynamic>)>[];
    expect(
      customPaint,
      paints..everything((Symbol method, List<dynamic> arguments) {
        if (method == #drawPath || method == #drawCircle) {
          calls.add((method, arguments));
        }
        return true;
      }),
    );
    return calls;
  }

  // The track and the active indicator are told apart by their default colors.
  _PaintedIndicator paintedIndicator(WidgetTester tester) {
    Path? track;
    Path? activeIndicator;
    double? trackDotRadius;
    double? activeIndicatorDotRadius;
    var rotation = 0.0;
    expect(
      customPaint,
      paints..everything((Symbol method, List<dynamic> arguments) {
        if (method == #rotate) {
          rotation = arguments[0] as double;
        } else if (method == #drawPath || method == #drawCircle) {
          final isTrack =
              (arguments.last as Paint).color.toARGB32() ==
              theme.colorScheme.secondaryContainer.toARGB32();
          if (method == #drawPath) {
            final path = arguments[0] as Path;
            isTrack ? track = path : activeIndicator = path;
          } else {
            final radius = arguments[1] as double;
            isTrack ? trackDotRadius = radius : activeIndicatorDotRadius = radius;
          }
        }
        return true;
      }),
    );
    return (
      track: track,
      activeIndicator: activeIndicator,
      trackDotRadius: trackDotRadius,
      activeIndicatorDotRadius: activeIndicatorDotRadius,
      rotation: rotation,
    );
  }

  // Everything that the indicator passes to the canvas, as text, so that two
  // paints can be compared.
  String describePaint(WidgetTester tester) {
    String describePaintOf(Paint paint) {
      return '${paint.color} ${paint.style} ${paint.strokeWidth} ${paint.strokeCap}';
    }

    final description = StringBuffer();
    expect(
      customPaint,
      paints..everything((Symbol method, List<dynamic> arguments) {
        switch (method) {
          case #rotate:
            description.writeln('rotate ${(arguments[0] as double).toStringAsFixed(4)}');
          case #drawPath:
            description.write('path ${describePaintOf(arguments[1] as Paint)}');
            for (final ui.PathMetric metric in (arguments[0] as Path).computeMetrics()) {
              description.write(' length ${metric.length.toStringAsFixed(3)}');
              for (var i = 0; i <= 8; i++) {
                final Offset point = metric.getTangentForOffset(metric.length * i / 8)!.position;
                description.write(
                  ' (${point.dx.toStringAsFixed(3)}, ${point.dy.toStringAsFixed(3)})',
                );
              }
            }
            description.writeln();
          case #drawCircle:
            final center = arguments[0] as Offset;
            description.writeln(
              'circle ${describePaintOf(arguments[2] as Paint)} '
              '(${center.dx.toStringAsFixed(3)}, ${center.dy.toStringAsFixed(3)}) '
              '${(arguments[1] as double).toStringAsFixed(3)}',
            );
          case #drawArc:
            description.writeln(
              'arc ${describePaintOf(arguments[4] as Paint)} ${arguments[0]} '
              '${(arguments[1] as double).toStringAsFixed(4)} '
              '${(arguments[2] as double).toStringAsFixed(4)}',
            );
        }
        return true;
      }),
    );
    return description.toString();
  }

  double lengthOf(Path path) {
    return path.computeMetrics().fold(0, (double sum, ui.PathMetric metric) => sum + metric.length);
  }

  // The distance from `center` to the point at `distance` along the path.
  double radiusAt(ui.PathMetric metric, double distance, {Offset center = defaultCenter}) {
    return (metric.getTangentForOffset(distance)!.position - center).distance;
  }

  // The distances from `center` to the nearest and to the furthest point of the
  // path.
  ({double nearest, double furthest}) radiiOf(Path path, {Offset center = defaultCenter}) {
    double nearest = double.infinity;
    var furthest = 0.0;
    for (final ui.PathMetric metric in path.computeMetrics()) {
      for (double distance = 0; distance <= metric.length; distance += 0.05) {
        final double radius = radiusAt(metric, distance, center: center);
        nearest = math.min(nearest, radius);
        furthest = math.max(furthest, radius);
      }
    }
    return (nearest: nearest, furthest: furthest);
  }

  // The depth of the wave of the path.
  double depthOf(Path path, {Offset center = defaultCenter}) {
    final ({double nearest, double furthest}) radii = radiiOf(path, center: center);
    return radii.furthest - radii.nearest;
  }

  // The position around the ring of the point at `distance` along the path,
  // clockwise from 12 o'clock in logical pixels.
  double arcPositionAt(
    Path path,
    double distance, {
    Offset center = defaultCenter,
    double radius = defaultRadius,
  }) {
    final ui.PathMetric metric = path.computeMetrics().first;
    final Offset delta = metric.getTangentForOffset(distance)!.position - center;
    return (math.atan2(delta.dx, -delta.dy) % (2 * math.pi)) * radius;
  }

  // The position around the ring of the first trough of the wave, which is
  // where the path is the closest to `center`. The distance along a wavy path
  // doesn't grow evenly with the angle, so the trough is located by its angle.
  double firstTroughOf(Path path, {Offset center = defaultCenter, double radius = defaultRadius}) {
    final ui.PathMetric metric = path.computeMetrics().first;
    const step = 0.02;
    for (var distance = step; distance < metric.length - step; distance += step) {
      final double current = radiusAt(metric, distance, center: center);
      if (current < radiusAt(metric, distance - step, center: center) &&
          current <= radiusAt(metric, distance + step, center: center)) {
        return arcPositionAt(path, distance, center: center, radius: radius);
      }
    }
    fail('The path has no trough.');
  }

  // The distance between `a` and `b` on a scale that repeats every `period`.
  double cyclicDistance(double a, double b, double period) {
    final double delta = (a - b) % period;
    return math.min(delta, period - delta);
  }

  // Checks what a determinate indicator with a value of 0.5 paints.
  void expectHalfIndicator(
    WidgetTester tester, {
    required Color color,
    required Color trackColor,
    required double radius,
    required double strokeWidth,
    required StrokeCap strokeCap,
    required double trackGap,
    required double waveDepth,
    required double wavelength,
  }) {
    final Offset center = tester.getSize(customPaint).center(Offset.zero);
    final double endRadius = strokeCap == StrokeCap.round ? strokeWidth / 2 : 0;

    final List<(Symbol, List<dynamic>)> calls = paintedDrawCalls(tester);
    expect(calls, hasLength(2));

    final (Symbol trackMethod, List<dynamic> trackArguments) = calls[0];
    expect(trackMethod, #drawPath);
    final track = trackArguments[0] as Path;
    final trackPaint = trackArguments[1] as Paint;
    expect(trackPaint.color, isSameColorAs(trackColor));
    expect(trackPaint.style, PaintingStyle.stroke);
    expect(trackPaint.strokeWidth, strokeWidth);
    expect(trackPaint.strokeCap, strokeCap);
    final ({double nearest, double furthest}) trackRadii = radiiOf(track, center: center);
    expect(trackRadii.nearest, closeTo(radius, 0.05));
    expect(trackRadii.furthest, closeTo(radius, 0.05));
    // The track starts after the active indicator and the gap, and its path is
    // inset by the radius of its end.
    expect(
      arcPositionAt(track, 0, center: center, radius: radius),
      closeTo(math.pi * radius + trackGap + endRadius, 0.05),
    );

    final (Symbol activeMethod, List<dynamic> activeArguments) = calls[1];
    expect(activeMethod, #drawPath);
    final activeIndicator = activeArguments[0] as Path;
    final activePaint = activeArguments[1] as Paint;
    expect(activePaint.color, isSameColorAs(color));
    expect(activePaint.style, PaintingStyle.stroke);
    expect(activePaint.strokeWidth, strokeWidth);
    expect(activePaint.strokeCap, strokeCap);
    final ({double nearest, double furthest}) activeRadii = radiiOf(
      activeIndicator,
      center: center,
    );
    // The peaks of the wave are on the track, and the troughs are inside of it.
    expect(activeRadii.furthest, closeTo(radius, 0.05));
    expect(activeRadii.furthest - activeRadii.nearest, closeTo(waveDepth, 0.3));
    // The wave starts with a trough at 12 o'clock, so the next one is a
    // wavelength away.
    expect(
      firstTroughOf(activeIndicator, center: center, radius: radius),
      closeTo(wavelength, 0.3),
    );
  }

  // The smallest and the largest angle of a painted pixel, in degrees clockwise
  // from 12 o'clock. The signed angles are in the range of -180 to 180, and the
  // others in the range of 0 to 360.
  //
  // The indicator has to paint in black. It is measured from its pixels, as its
  // paths don't include its stroke caps.
  Future<({double signedStart, double signedEnd, double start, double end})> measurePaintedAngles(
    WidgetTester tester,
    Widget child,
  ) async {
    const boundaryKey = ValueKey<String>('boundary');
    // Four device pixels per logical pixel put the precision of a measured edge
    // at a quarter of a pixel.
    const pixelRatio = 4.0;

    await tester.pumpWidget(
      buildApp(
        RepaintBoundary(
          key: boundaryKey,
          child: ColoredBox(
            color: const Color(0xFFFFFFFF),
            child: SizedBox.square(dimension: 260, child: Center(child: child)),
          ),
        ),
      ),
    );
    final RenderRepaintBoundary boundary = tester.renderObject(find.byKey(boundaryKey));

    double signedStart = double.infinity;
    double signedEnd = double.negativeInfinity;
    double start = double.infinity;
    double end = double.negativeInfinity;

    await tester.runAsync(() async {
      final ui.Image image = await boundary.toImage(pixelRatio: pixelRatio);
      final ByteData? data = await image.toByteData();
      final Uint8List pixels = data!.buffer.asUint8List();
      final int width = image.width;
      final center = Offset(width / 2, image.height / 2);

      for (var y = 0; y < image.height; y++) {
        for (var x = 0; x < width; x++) {
          // A pixel counts as painted when it is at least half covered.
          if (pixels[(y * width + x) * 4] > 127) {
            continue;
          }

          final Offset delta = Offset(x + 0.5, y + 0.5) - center;
          final double signed = math.atan2(delta.dx, -delta.dy) * 180 / math.pi;
          signedStart = math.min(signedStart, signed);
          signedEnd = math.max(signedEnd, signed);
          final double unsigned = signed % 360;
          start = math.min(start, unsigned);
          end = math.max(end, unsigned);
        }
      }

      image.dispose();
    });

    return (signedStart: signedStart, signedEnd: signedEnd, start: start, end: end);
  }

  test('ProgressIndicatorShape ==, hashCode, and toString', () {
    // Not const, so that they aren't identical to the const instances.
    // ignore: prefer_const_constructors
    final flatShape = ProgressIndicatorShape.flat();
    // ignore: prefer_const_constructors
    final wavyShape = ProgressIndicatorShape.wavy();

    expect(flatShape, const ProgressIndicatorShape.flat());
    expect(flatShape.hashCode, const ProgressIndicatorShape.flat().hashCode);
    expect(wavyShape, const ProgressIndicatorShape.wavy());
    expect(wavyShape.hashCode, const ProgressIndicatorShape.wavy().hashCode);
    expect(flatShape, isNot(wavyShape));

    expect(flatShape.toString(), 'ProgressIndicatorShape.flat');
    expect(wavyShape.toString(), 'ProgressIndicatorShape.wavy');
  });

  testWidgets('CircularProgressIndicator is flat by default in Material 3 Expressive', (
    WidgetTester tester,
  ) async {
    const Widget indicator = CircularProgressIndicator(value: 0.5);

    await tester.pumpWidget(buildApp(Theme(data: ThemeData(), child: indicator)));
    final String material3 = describePaint(tester);
    expect(material3, contains('arc'));

    await tester.pumpWidget(buildApp(indicator));
    expect(describePaint(tester), material3);

    await tester.pumpWidget(
      buildApp(const CircularProgressIndicator(value: 0.5, shape: ProgressIndicatorShape.flat())),
    );
    expect(describePaint(tester), material3);
  });

  testWidgets('CircularProgressIndicator is only wavy in Material 3 Expressive', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      buildApp(Theme(data: ThemeData(), child: const CircularProgressIndicator(value: 0.5))),
    );
    final String flat = describePaint(tester);
    expect(flat, contains('arc'));

    await tester.pumpWidget(buildApp(Theme(data: ThemeData(), child: halfIndicator)));
    expect(describePaint(tester), flat);

    await tester.pumpWidget(
      buildApp(
        const ProgressIndicatorTheme(
          data: ProgressIndicatorThemeData(variant: StyleVariant.material3),
          child: halfIndicator,
        ),
      ),
    );
    expect(describePaint(tester), flat);

    await tester.pumpWidget(buildApp(halfIndicator));
    expect(describePaint(tester), isNot(contains('arc')));
  });

  testWidgets('CircularProgressIndicator is not wavy when ThemeData.useMaterial3 is false', (
    WidgetTester tester,
  ) async {
    final material2 = ThemeData(
      useMaterial3: false,
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        variant: StyleVariant.material3Expressive,
      ),
    );

    await tester.pumpWidget(
      buildApp(Theme(data: material2, child: const CircularProgressIndicator(value: 0.5))),
    );
    final String flat = describePaint(tester);
    expect(flat, contains('arc'));

    await tester.pumpWidget(buildApp(Theme(data: material2, child: halfIndicator)));
    expect(describePaint(tester), flat);
  });

  testWidgets('CircularProgressIndicator uses the circularShape of the theme', (
    WidgetTester tester,
  ) async {
    const Widget indicator = CircularProgressIndicator(value: 0.5);

    await tester.pumpWidget(buildApp(halfIndicator));
    final String wavyIndicator = describePaint(tester);

    await tester.pumpWidget(
      buildApp(
        const ProgressIndicatorTheme(
          data: ProgressIndicatorThemeData(circularShape: wavy),
          child: indicator,
        ),
      ),
    );
    expect(describePaint(tester), wavyIndicator);

    await tester.pumpWidget(
      buildApp(
        Theme(
          data: ThemeData(
            progressIndicatorTheme: const ProgressIndicatorThemeData(
              variant: StyleVariant.material3Expressive,
              circularShape: wavy,
            ),
          ),
          child: indicator,
        ),
      ),
    );
    expect(describePaint(tester), wavyIndicator);
  });

  testWidgets('CircularProgressIndicator prefers its shape over the theme', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildApp(const CircularProgressIndicator(value: 0.5)));
    final String flat = describePaint(tester);

    await tester.pumpWidget(
      buildApp(
        const ProgressIndicatorTheme(
          data: ProgressIndicatorThemeData(circularShape: wavy),
          child: CircularProgressIndicator(value: 0.5, shape: ProgressIndicatorShape.flat()),
        ),
      ),
    );
    expect(describePaint(tester), flat);
  });

  testWidgets('CircularProgressIndicator.adaptive is wavy on non-Apple platforms', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildApp(halfIndicator));
    final String wavyIndicator = describePaint(tester);

    for (final platform in <TargetPlatform>[
      TargetPlatform.android,
      TargetPlatform.fuchsia,
      TargetPlatform.linux,
      TargetPlatform.windows,
    ]) {
      await tester.pumpWidget(
        buildApp(
          Theme(
            data: theme.copyWith(platform: platform),
            child: const CircularProgressIndicator.adaptive(value: 0.5, shape: wavy),
          ),
        ),
      );
      expect(describePaint(tester), wavyIndicator, reason: '$platform');
    }
  });

  testWidgets('CircularProgressIndicator.adaptive ignores its shape on Apple platforms', (
    WidgetTester tester,
  ) async {
    for (final platform in <TargetPlatform>[TargetPlatform.iOS, TargetPlatform.macOS]) {
      await tester.pumpWidget(
        buildApp(
          Theme(
            data: theme.copyWith(platform: platform),
            child: const CircularProgressIndicator.adaptive(value: 0.5, shape: wavy),
          ),
        ),
      );
      expect(find.byType(CupertinoActivityIndicator), findsOneWidget, reason: '$platform');
    }
  });

  // The wavy indicator is drawn with paths, and never with an arc.
  testWidgets('RefreshProgressIndicator ignores the circularShape of the theme', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      buildApp(
        const ProgressIndicatorTheme(
          data: ProgressIndicatorThemeData(circularShape: wavy),
          child: RefreshProgressIndicator(value: 0.5),
        ),
      ),
    );
    expect(find.byType(RefreshProgressIndicator), paints..arc());
  });

  testWidgets('Wavy CircularProgressIndicator has the default size', (WidgetTester tester) async {
    await tester.pumpWidget(buildApp(halfIndicator));
    expect(tester.getSize(indicator), const Size.square(48));
  });

  testWidgets('Wavy CircularProgressIndicator respects constraints', (WidgetTester tester) async {
    await tester.pumpWidget(
      buildApp(
        const CircularProgressIndicator(
          shape: wavy,
          value: 0.5,
          constraints: BoxConstraints.tightFor(width: 72, height: 64),
        ),
      ),
    );
    expect(tester.getSize(indicator), const Size(72, 64));

    await tester.pumpWidget(
      buildApp(
        const ProgressIndicatorTheme(
          data: ProgressIndicatorThemeData(
            constraints: BoxConstraints.tightFor(width: 30, height: 40),
          ),
          child: halfIndicator,
        ),
      ),
    );
    expect(tester.getSize(indicator), const Size(30, 40));
  });

  testWidgets('Wavy CircularProgressIndicator fills tight constraints', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildApp(const SizedBox(width: 100, height: 80, child: halfIndicator)));
    expect(tester.getSize(indicator), const Size(100, 80));

    await tester.pumpWidget(buildApp(const SizedBox.square(dimension: 24, child: halfIndicator)));
    expect(tester.getSize(indicator), const Size.square(24));
  });

  testWidgets('Wavy CircularProgressIndicator respects padding', (WidgetTester tester) async {
    await tester.pumpWidget(
      buildApp(
        const CircularProgressIndicator(shape: wavy, value: 0.5, padding: EdgeInsets.all(6)),
      ),
    );
    expect(tester.getSize(indicator), const Size.square(60));

    await tester.pumpWidget(
      buildApp(
        const ProgressIndicatorTheme(
          data: ProgressIndicatorThemeData(circularTrackPadding: EdgeInsets.all(10)),
          child: halfIndicator,
        ),
      ),
    );
    expect(tester.getSize(indicator), const Size.square(68));
  });

  testWidgets('Wavy CircularProgressIndicator keeps its state when a padding is added', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildApp(halfIndicator));
    final Element element = tester.element(customPaint);

    await tester.pumpWidget(
      buildApp(
        const CircularProgressIndicator(shape: wavy, value: 0.5, padding: EdgeInsets.all(6)),
      ),
    );
    expect(tester.element(customPaint), same(element));
  });

  testWidgets('Wavy CircularProgressIndicator does not crash at zero area', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      buildApp(
        const SizedBox.shrink(
          child: Row(
            children: <Widget>[
              Expanded(child: CircularProgressIndicator(shape: wavy, value: 0.5)),
              Expanded(child: CircularProgressIndicator(shape: wavy)),
            ],
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'Wavy CircularProgressIndicator paints nothing and does not animate when the stroke leaves no room',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        buildApp(
          const CircularProgressIndicator(
            shape: wavy,
            value: 0.5,
            strokeWidth: 20,
            constraints: BoxConstraints.tightFor(width: 20, height: 20),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(paintedDrawCalls(tester), isEmpty);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets('Wavy CircularProgressIndicator paints nothing when its ring has almost no radius', (
    WidgetTester tester,
  ) async {
    const constraints = BoxConstraints.tightFor(width: 4.0000001, height: 4.0000001);

    await tester.pumpWidget(
      buildApp(const CircularProgressIndicator(shape: wavy, value: 0.5, constraints: constraints)),
    );
    expect(tester.takeException(), isNull);
    expect(paintedDrawCalls(tester), isEmpty);

    await tester.pumpWidget(
      buildApp(const CircularProgressIndicator(shape: wavy, constraints: constraints)),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    expect(paintedDrawCalls(tester), isEmpty);
  });

  testWidgets('Wavy CircularProgressIndicator paints again after its ring had no radius', (
    WidgetTester tester,
  ) async {
    Widget sized(double size) {
      return CircularProgressIndicator(
        shape: wavy,
        value: 0.5,
        constraints: BoxConstraints.tightFor(width: size, height: size),
      );
    }

    await tester.pumpWidget(buildApp(sized(4)));
    expect(paintedDrawCalls(tester), isEmpty);

    await tester.pumpWidget(buildApp(sized(48)));
    expect(paintedDrawCalls(tester), hasLength(2));
  });

  testWidgets('Wavy CircularProgressIndicator has the default appearance', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildApp(halfIndicator));

    expectHalfIndicator(
      tester,
      color: theme.colorScheme.primary,
      trackColor: theme.colorScheme.secondaryContainer,
      radius: 22,
      strokeWidth: 4,
      strokeCap: StrokeCap.round,
      trackGap: 4,
      // Twice the amplitude of 1.6 pixels.
      waveDepth: 3.2,
      wavelength: defaultWavelength,
    );
  });

  testWidgets('Wavy CircularProgressIndicator can be customized', (WidgetTester tester) async {
    await tester.pumpWidget(
      buildApp(
        const CircularProgressIndicator(
          shape: wavy,
          value: 0.5,
          color: Color(0xFFFF0000),
          backgroundColor: Color(0xFF0000FF),
          constraints: BoxConstraints.tightFor(width: 96, height: 96),
          strokeWidth: 6,
          strokeAlign: CircularProgressIndicator.strokeAlignCenter,
          strokeCap: StrokeCap.butt,
          trackGap: 10,
        ),
      ),
    );

    expectHalfIndicator(
      tester,
      color: const Color(0xFFFF0000),
      trackColor: const Color(0xFF0000FF),
      // A stroke that is centered on the bounds.
      radius: 48,
      strokeWidth: 6,
      strokeCap: StrokeCap.butt,
      trackGap: 10,
      // Twice the amplitude of 1.6 pixels.
      waveDepth: 3.2,
      // The wavelength nearest to 15 pixels that fits the ring a whole number
      // of times.
      wavelength: 2 * math.pi * 48 / 20,
    );
  });

  testWidgets('Wavy CircularProgressIndicator can be themed', (WidgetTester tester) async {
    const data = ProgressIndicatorThemeData(
      color: Color(0xFFFF0000),
      circularTrackColor: Color(0xFF0000FF),
      constraints: BoxConstraints.tightFor(width: 96, height: 96),
      strokeWidth: 6,
      strokeAlign: CircularProgressIndicator.strokeAlignCenter,
      strokeCap: StrokeCap.butt,
      trackGap: 10,
      circularTrackPadding: EdgeInsets.all(8),
      variant: StyleVariant.material3Expressive,
    );

    void expectThemed() {
      expect(tester.getSize(indicator), const Size.square(112));
      expectHalfIndicator(
        tester,
        color: const Color(0xFFFF0000),
        trackColor: const Color(0xFF0000FF),
        radius: 48,
        strokeWidth: 6,
        strokeCap: StrokeCap.butt,
        trackGap: 10,
        waveDepth: 3.2,
        wavelength: 2 * math.pi * 48 / 20,
      );
    }

    await tester.pumpWidget(
      buildApp(const ProgressIndicatorTheme(data: data, child: halfIndicator)),
    );
    expectThemed();

    await tester.pumpWidget(
      buildApp(
        Theme(
          data: ThemeData(progressIndicatorTheme: data),
          child: halfIndicator,
        ),
      ),
    );
    expectThemed();
  });

  testWidgets('Wavy CircularProgressIndicator prefers its own properties over the theme', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      buildApp(
        const ProgressIndicatorTheme(
          data: ProgressIndicatorThemeData(
            color: Color(0xFF00FF00),
            circularTrackColor: Color(0xFF00FFFF),
            constraints: BoxConstraints.tightFor(width: 60, height: 60),
            strokeWidth: 2,
            strokeAlign: CircularProgressIndicator.strokeAlignOutside,
            strokeCap: StrokeCap.round,
            trackGap: 1,
            circularTrackPadding: EdgeInsets.all(20),
          ),
          child: CircularProgressIndicator(
            shape: wavy,
            value: 0.5,
            color: Color(0xFFFF0000),
            backgroundColor: Color(0xFF0000FF),
            constraints: BoxConstraints.tightFor(width: 96, height: 96),
            strokeWidth: 6,
            strokeAlign: CircularProgressIndicator.strokeAlignCenter,
            strokeCap: StrokeCap.butt,
            trackGap: 10,
            padding: EdgeInsets.all(8),
          ),
        ),
      ),
    );

    expect(tester.getSize(indicator), const Size.square(112));
    expectHalfIndicator(
      tester,
      color: const Color(0xFFFF0000),
      trackColor: const Color(0xFF0000FF),
      radius: 48,
      strokeWidth: 6,
      strokeCap: StrokeCap.butt,
      trackGap: 10,
      waveDepth: 3.2,
      wavelength: 2 * math.pi * 48 / 20,
    );
  });

  testWidgets('Wavy CircularProgressIndicator respects strokeAlign', (WidgetTester tester) async {
    Future<double> trackRadius(double strokeAlign) async {
      await tester.pumpWidget(
        buildApp(
          CircularProgressIndicator(
            shape: wavy,
            value: 0.5,
            constraints: const BoxConstraints.tightFor(width: 200, height: 200),
            strokeWidth: 8,
            strokeAlign: strokeAlign,
          ),
        ),
      );
      final Path track = paintedIndicator(tester).track!;
      return radiusAt(track.computeMetrics().first, 0, center: const Offset(100, 100));
    }

    expect(await trackRadius(CircularProgressIndicator.strokeAlignInside), closeTo(96, 0.01));
    expect(await trackRadius(CircularProgressIndicator.strokeAlignCenter), closeTo(100, 0.01));
    expect(await trackRadius(CircularProgressIndicator.strokeAlignOutside), closeTo(104, 0.01));
  });

  testWidgets('Wavy CircularProgressIndicator is not mirrored in RTL', (WidgetTester tester) async {
    for (final child in const <Widget>[
      halfIndicator,
      CircularProgressIndicator(shape: wavy, value: 1),
      CircularProgressIndicator(shape: wavy),
    ]) {
      await tester.pumpWidget(
        buildApp(Directionality(textDirection: TextDirection.ltr, child: child)),
      );
      final String ltr = describePaint(tester);

      await tester.pumpWidget(
        buildApp(Directionality(textDirection: TextDirection.rtl, child: child)),
      );
      expect(describePaint(tester), ltr);
    }
  });

  testWidgets('Wavy CircularProgressIndicator puts the peaks of its wave on the track', (
    WidgetTester tester,
  ) async {
    for (final size in <double>[32, 48, 200]) {
      await tester.pumpWidget(
        buildApp(
          CircularProgressIndicator(
            shape: wavy,
            value: 0.5,
            constraints: BoxConstraints.tightFor(width: size, height: size),
          ),
        ),
      );

      final center = Offset(size / 2, size / 2);
      final _PaintedIndicator painted = paintedIndicator(tester);
      final ({double nearest, double furthest}) track = radiiOf(painted.track!, center: center);
      final ({double nearest, double furthest}) activeIndicator = radiiOf(
        painted.activeIndicator!,
        center: center,
      );
      final reason = 'size $size';

      expect(track.nearest, closeTo(size / 2 - 2, 0.05), reason: reason);
      expect(track.furthest, closeTo(size / 2 - 2, 0.05), reason: reason);
      expect(activeIndicator.furthest, closeTo(size / 2 - 2, 0.05), reason: reason);
      expect(activeIndicator.nearest, lessThan(size / 2 - 3), reason: reason);
    }
  });

  // A stroke cap that extends past the value would overshoot by about 2.4
  // degrees here. The active indicator is flat at a value of 0.1.
  for (final StrokeCap strokeCap in StrokeCap.values) {
    testWidgets('Wavy CircularProgressIndicator ends its active indicator exactly at its value '
        'with a ${strokeCap.name} stroke cap', (WidgetTester tester) async {
      final ({double signedStart, double signedEnd, double start, double end}) painted =
          await measurePaintedAngles(
            tester,
            CircularProgressIndicator(
              shape: wavy,
              value: 0.1,
              constraints: const BoxConstraints.tightFor(width: 200, height: 200),
              strokeWidth: 8,
              strokeCap: strokeCap,
              color: const Color(0xFF000000),
              backgroundColor: const Color(0x00000000),
            ),
          );
      expect(painted.signedStart, closeTo(0, 0.75));
      expect(painted.signedEnd, closeTo(36, 0.75));
    });

    testWidgets(
      'Wavy CircularProgressIndicator keeps the track gap with a ${strokeCap.name} stroke cap',
      (WidgetTester tester) async {
        final ({double signedStart, double signedEnd, double start, double end}) painted =
            await measurePaintedAngles(
              tester,
              CircularProgressIndicator(
                shape: wavy,
                value: 0.25,
                constraints: const BoxConstraints.tightFor(width: 200, height: 200),
                strokeWidth: 8,
                strokeCap: strokeCap,
                trackGap: 8,
                color: const Color(0x00000000),
                backgroundColor: const Color(0xFF000000),
              ),
            );
        // The gap of 8 pixels along a ring with a radius of 96 pixels.
        const double gap = 8 / 96 * 180 / math.pi;
        expect(painted.start, closeTo(90 + gap, 0.75));
        expect(painted.end, closeTo(360 - gap, 0.75));
      },
    );
  }

  testWidgets(
    'Wavy CircularProgressIndicator draws the same flat ends for the butt and square caps',
    (WidgetTester tester) async {
      Future<String> painted(StrokeCap strokeCap) async {
        await tester.pumpWidget(
          buildApp(CircularProgressIndicator(shape: wavy, value: 0.5, strokeCap: strokeCap)),
        );
        return describePaint(tester);
      }

      final String butt = await painted(StrokeCap.butt);
      expect(await painted(StrokeCap.square), butt);
      expect(await painted(StrokeCap.round), isNot(butt));
    },
  );

  testWidgets('Wavy CircularProgressIndicator clamps its value', (WidgetTester tester) async {
    Future<String> painted(double value) async {
      await tester.pumpWidget(buildApp(CircularProgressIndicator(shape: wavy, value: value)));
      return describePaint(tester);
    }

    expect(await painted(2), await painted(1));
    expect(await painted(-1), await painted(0));
  });

  testWidgets('Wavy CircularProgressIndicator paints only its track at zero', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildApp(const CircularProgressIndicator(shape: wavy, value: 0)));

    expect(paintedDrawCalls(tester), hasLength(1));
    final _PaintedIndicator painted = paintedIndicator(tester);
    // The track has no gap, and closes the ring.
    expect(lengthOf(painted.track!), closeTo(defaultRingLength, 1));
  });

  testWidgets('Wavy CircularProgressIndicator paints only its active indicator when complete', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildApp(const CircularProgressIndicator(shape: wavy, value: 1)));

    expect(paintedDrawCalls(tester), hasLength(1));
    final _PaintedIndicator painted = paintedIndicator(tester);
    expect(lengthOf(painted.activeIndicator!), closeTo(defaultRingLength, 1));
  });

  // A segment that is shorter than its two round ends is drawn as a scaled dot,
  // so that it grows in and shrinks away instead of popping in and out.
  testWidgets('Wavy CircularProgressIndicator grows its active indicator from nothing', (
    WidgetTester tester,
  ) async {
    Future<_PaintedIndicator> painted(double value) async {
      await tester.pumpWidget(buildApp(CircularProgressIndicator(shape: wavy, value: value)));
      return paintedIndicator(tester);
    }

    final _PaintedIndicator empty = await painted(0);
    expect(empty.activeIndicator, isNull);
    expect(empty.activeIndicatorDotRadius, isNull);

    // The radius of the dot is half of the length that the value stands for,
    // up to the 2 pixels of a full round end.
    expect((await painted(0.005)).activeIndicatorDotRadius, closeTo(0.345, 0.01));
    expect((await painted(0.01)).activeIndicatorDotRadius, closeTo(0.691, 0.01));
    expect((await painted(0.02)).activeIndicatorDotRadius, closeTo(1.382, 0.01));

    final _PaintedIndicator long = await painted(0.03);
    expect(long.activeIndicatorDotRadius, isNull);
    expect(long.activeIndicator, isNotNull);
  });

  testWidgets('Wavy CircularProgressIndicator shrinks its track to nothing', (
    WidgetTester tester,
  ) async {
    Future<_PaintedIndicator> painted(double value) async {
      await tester.pumpWidget(buildApp(CircularProgressIndicator(shape: wavy, value: value)));
      return paintedIndicator(tester);
    }

    expect((await painted(0.9)).track, isNotNull);

    // The track has 8 pixels of gaps, and what is left of the ring for it is
    // twice the radius of its dot.
    expect((await painted(0.92)).trackDotRadius, closeTo(1.529, 0.05));
    expect((await painted(0.93)).trackDotRadius, closeTo(0.838, 0.05));
    expect((await painted(0.94)).trackDotRadius, closeTo(0.147, 0.05));

    final _PaintedIndicator gone = await painted(0.95);
    expect(gone.track, isNull);
    expect(gone.trackDotRadius, isNull);
  });

  testWidgets('Wavy CircularProgressIndicator does not shrink a short segment with flat ends', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      buildApp(
        const CircularProgressIndicator(shape: wavy, value: 0.01, strokeCap: StrokeCap.butt),
      ),
    );

    final _PaintedIndicator painted = paintedIndicator(tester);
    expect(painted.activeIndicatorDotRadius, isNull);
    expect(lengthOf(painted.activeIndicator!), closeTo(0.01 * defaultRingLength, 0.01));
  });

  // When the active indicator shrinks to a dot, the path of the previous value
  // must not be painted again.
  testWidgets('Wavy CircularProgressIndicator drops its path when it shrinks to a dot', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildApp(halfIndicator));
    expect(paintedDrawCalls(tester).map(((Symbol, List<dynamic>) call) => call.$1), <Symbol>[
      #drawPath,
      #drawPath,
    ]);

    await tester.pumpWidget(buildApp(const CircularProgressIndicator(shape: wavy, value: 0.01)));
    await tester.pump(const Duration(milliseconds: 600));
    expect(paintedDrawCalls(tester).map(((Symbol, List<dynamic>) call) => call.$1), <Symbol>[
      #drawPath,
      #drawCircle,
    ]);

    await tester.pumpWidget(buildApp(const CircularProgressIndicator(shape: wavy, value: 0)));
    expect(paintedDrawCalls(tester).map(((Symbol, List<dynamic>) call) => call.$1), <Symbol>[
      #drawPath,
    ]);
  }, tags: 'reduced-web-test-set');

  testWidgets('Wavy CircularProgressIndicator opens its track gap over the first 1% of progress', (
    WidgetTester tester,
  ) async {
    // With flat ends the track starts right after the gap.
    Future<double> gap(double value) async {
      await tester.pumpWidget(
        buildApp(CircularProgressIndicator(shape: wavy, value: value, strokeCap: StrokeCap.butt)),
      );
      return arcPositionAt(paintedIndicator(tester).track!, 0) - value * defaultRingLength;
    }

    expect(await gap(0.0025), closeTo(1, 0.05));
    expect(await gap(0.005), closeTo(2, 0.05));
    expect(await gap(0.01), closeTo(4, 0.05));
    expect(await gap(0.5), closeTo(4, 0.05));
  });

  testWidgets('Wavy CircularProgressIndicator overlaps the ends of a nearly complete ring', (
    WidgetTester tester,
  ) async {
    Future<double> activeLength(double value) async {
      await tester.pumpWidget(buildApp(CircularProgressIndicator(shape: wavy, value: value)));
      return lengthOf(paintedIndicator(tester).activeIndicator!);
    }

    // The path is inset by the 2 pixel radius of its ends at both of them. Over
    // the last 1% of progress it is extended by up to 4 pixels, so that the
    // complete ring closes.
    final double ring = await activeLength(1);
    expect(ring, closeTo(defaultRingLength, 1));
    expect(await activeLength(0.98), closeTo(0.98 * ring - 4, 0.01));
    expect(await activeLength(0.99), closeTo(0.99 * ring - 4, 0.01));
    expect(await activeLength(0.995), closeTo(0.995 * ring - 4 + 2, 0.01));
  });

  testWidgets('Wavy CircularProgressIndicator overlaps both ends of a nearly complete track', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildApp(const CircularProgressIndicator(shape: wavy, value: 0.0005)));
    final Path track = paintedIndicator(tester).track!;

    // Each round end reaches 2 pixels past the end of the path, so an end
    // within 2 pixels of 12 o'clock crosses it.
    final double start = arcPositionAt(track, 0);
    final double end = defaultRingLength - arcPositionAt(track, lengthOf(track));
    expect(start, lessThan(2));
    expect(end, lessThan(2));
    expect(start, closeTo(end, 0.2));
  });

  testWidgets('Determinate wavy CircularProgressIndicator is flat outside of the wave range', (
    WidgetTester tester,
  ) async {
    Future<double> depth(double value) async {
      await tester.pumpWidget(
        buildApp(
          KeyedSubtree(
            key: UniqueKey(),
            child: CircularProgressIndicator(shape: wavy, value: value),
          ),
        ),
      );
      return depthOf(paintedIndicator(tester).activeIndicator!);
    }

    expect(await depth(0.05), closeTo(0, 0.01));
    expect(await depth(0.1), closeTo(0, 0.01));
    expect(await depth(0.11), greaterThan(1));
    expect(await depth(0.5), greaterThan(1));
    expect(await depth(0.94), greaterThan(1));
    expect(await depth(0.95), closeTo(0, 0.01));
    expect(await depth(1), closeTo(0, 0.01));
  });

  testWidgets('Determinate wavy CircularProgressIndicator does not animate while it is flat', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildApp(const CircularProgressIndicator(shape: wavy, value: 0.05)));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('Determinate wavy CircularProgressIndicator takes 500 ms to flatten and to wave', (
    WidgetTester tester,
  ) async {
    double depth() => depthOf(paintedIndicator(tester).activeIndicator!);

    await tester.pumpWidget(buildApp(halfIndicator));
    final double full = depth();

    // The wave flattens slowly at first: half way through, it still has 85% of
    // its amplitude.
    await tester.pumpWidget(buildApp(const CircularProgressIndicator(shape: wavy, value: 0.97)));
    await tester.pump(const Duration(milliseconds: 250));
    expect(depth(), closeTo(full * 0.846, 0.15));
    await tester.pump(const Duration(milliseconds: 249));
    expect(depth(), greaterThan(0));
    await tester.pump(const Duration(milliseconds: 1));
    expect(depth(), closeTo(0, 0.01));

    // It grows fast at first: half way through, it has 88% of its amplitude.
    await tester.pumpWidget(buildApp(halfIndicator));
    await tester.pump(const Duration(milliseconds: 250));
    expect(depth(), closeTo(full * 0.877, 0.15));
    await tester.pump(const Duration(milliseconds: 250));
    expect(depth(), closeTo(full, 0.01));
  });

  testWidgets('Wavy CircularProgressIndicator repaints its wave without rebuilding', (
    WidgetTester tester,
  ) async {
    var buildCount = 0;
    await tester.pumpWidget(
      buildApp(
        Builder(
          builder: (BuildContext context) {
            buildCount += 1;
            return halfIndicator;
          },
        ),
      ),
    );
    expect(tester.hasRunningAnimations, isTrue);
    final double before = firstTroughOf(paintedIndicator(tester).activeIndicator!);

    await tester.pump(const Duration(milliseconds: 300));
    final double after = firstTroughOf(paintedIndicator(tester).activeIndicator!);
    expect(cyclicDistance(before, after, defaultWavelength), greaterThan(1));
    expect(buildCount, 1);
  });

  testWidgets('Wavy CircularProgressIndicator moves its wave towards its start', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildApp(halfIndicator));
    final Path before = paintedIndicator(tester).activeIndicator!;

    // The wave moves by 15 pixels per second, which is 3 pixels in a fifth of a
    // second.
    await tester.pump(const Duration(milliseconds: 200));
    final Path after = paintedIndicator(tester).activeIndicator!;
    expect((firstTroughOf(before) - firstTroughOf(after)) % defaultWavelength, closeTo(3, 0.3));

    // The active indicator stays in place while the wave moves through it. It
    // starts the radius of its round end past 12 o'clock.
    expect(arcPositionAt(before, 0), closeTo(2, 0.5));
    expect(arcPositionAt(after, 0), closeTo(2, 0.5));
  });

  testWidgets('Wavy CircularProgressIndicator repeats its wave after one wave cycle', (
    WidgetTester tester,
  ) async {
    // The wave moves by 15 pixels per second, so it covers its rendered
    // wavelength of about 15.36 pixels in about 1.024 seconds.
    const cycle = Duration(microseconds: 1023926);

    double firstTrough() => firstTroughOf(paintedIndicator(tester).activeIndicator!);

    await tester.pumpWidget(buildApp(halfIndicator));
    final double first = firstTrough();

    await tester.pump(cycle);
    expect(cyclicDistance(firstTrough(), first, defaultWavelength), lessThan(0.1));

    await tester.pump(cycle ~/ 2);
    expect(
      cyclicDistance(firstTrough(), first, defaultWavelength),
      closeTo(defaultWavelength / 2, 0.1),
    );
  });

  // Five wavelengths of 15 pixels need a ring with a radius of about 11.94
  // pixels.
  testWidgets('Wavy CircularProgressIndicator is flat when its ring is too small for five waves', (
    WidgetTester tester,
  ) async {
    Future<double> depth(double size) async {
      await tester.pumpWidget(buildApp(SizedBox.square(dimension: size, child: halfIndicator)));
      return depthOf(paintedIndicator(tester).activeIndicator!, center: Offset(size / 2, size / 2));
    }

    // The radius of the ring is 2 pixels less than half of the size.
    expect(await depth(16), closeTo(0, 0.01));
    expect(await depth(24), closeTo(0, 0.01));
    expect(await depth(27.8), closeTo(0, 0.01));
    expect(await depth(28), greaterThan(1));
    expect(await depth(48), greaterThan(1));
    expect(await depth(24), closeTo(0, 0.01));
  });

  testWidgets(
    'Determinate wavy CircularProgressIndicator does not animate when its ring is too small to wave',
    (WidgetTester tester) async {
      await tester.pumpWidget(buildApp(const SizedBox.square(dimension: 24, child: halfIndicator)));
      expect(tester.hasRunningAnimations, isFalse);

      await tester.pumpWidget(buildApp(const SizedBox.square(dimension: 48, child: halfIndicator)));
      expect(tester.hasRunningAnimations, isTrue);

      await tester.pumpWidget(buildApp(const SizedBox.square(dimension: 24, child: halfIndicator)));
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  // The cost of building the ring grows faster than the number of its wave
  // cycles, so a very large ring is drawn with longer waves instead.
  testWidgets('Wavy CircularProgressIndicator draws at most 200 wave cycles', (
    WidgetTester tester,
  ) async {
    Future<double> wavelength(double size) async {
      await tester.pumpWidget(
        buildApp(
          OverflowBox(
            maxWidth: size,
            maxHeight: size,
            child: CircularProgressIndicator(
              value: 0.5,
              shape: wavy,
              constraints: BoxConstraints.tightFor(width: size, height: size),
            ),
          ),
        ),
      );
      return firstTroughOf(
        paintedIndicator(tester).activeIndicator!,
        center: Offset(size / 2, size / 2),
        radius: size / 2 - 2,
      );
    }

    // 199 wavelengths of 15 pixels fit around this ring.
    expect(await wavelength(954), closeTo(15, 0.3));
    // 418 wavelengths of 15 pixels would fit around this one, which is drawn
    // with 200 wavelengths of 31.35 pixels.
    expect(await wavelength(2000), closeTo(31.35, 0.3));
  });

  testWidgets('Indeterminate wavy CircularProgressIndicator keeps animating', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildApp(const CircularProgressIndicator(shape: wavy)));
    expect(tester.hasRunningAnimations, isTrue);
    final String first = describePaint(tester);

    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.hasRunningAnimations, isTrue);
    expect(describePaint(tester), isNot(first));
  });

  testWidgets('Indeterminate wavy CircularProgressIndicator paints its track', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildApp(const CircularProgressIndicator(shape: wavy)));

    final _PaintedIndicator painted = paintedIndicator(tester);
    expect(painted.track, isNotNull);
    expect(painted.activeIndicator, isNotNull);
  });

  testWidgets('Indeterminate wavy CircularProgressIndicator waves at its full amplitude', (
    WidgetTester tester,
  ) async {
    // Half way through a cycle, where the active indicator is at its longest.
    final controller = AnimationController(vsync: tester, value: 2.5 / 494);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      buildApp(CircularProgressIndicator(shape: wavy, controller: controller)),
    );
    // Twice the amplitude of 1.6 pixels.
    expect(depthOf(paintedIndicator(tester).activeIndicator!), closeTo(3.2, 0.3));
  });

  // A cycle of the indeterminate animation makes three turns, advances a
  // quarter turn four times, each over a twelfth of the cycle, and starts a
  // quarter turn in. The sweep grows from 0.1 to 0.87 of the ring over the
  // first half of the cycle, and shrinks back over the second.
  testWidgets('Indeterminate wavy CircularProgressIndicator sweeps and rotates on schedule', (
    WidgetTester tester,
  ) async {
    final controller = AnimationController(vsync: tester);
    addTearDown(controller.dispose);

    // With flat ends, the track starts where the sweep and the gap of 4 pixels
    // end.
    await tester.pumpWidget(
      buildApp(
        CircularProgressIndicator(shape: wavy, controller: controller, strokeCap: StrokeCap.butt),
      ),
    );

    // The elapsed fraction of the cycle, the rotation in degrees, and the sweep
    // as a fraction of the ring.
    const schedule = <(double, double, double)>[
      (0, 90, 0.1),
      (1 / 24, 213.964, 0.1766),
      (1 / 8, 315, 0.5679),
      (1 / 4, 450, 0.7756),
      (7 / 24, 573.964, 0.8096),
      (1 / 2, 810, 0.87),
      (3 / 4, 1170, 0.1944),
      (23 / 24, 1485, 0.1019),
    ];

    for (final (double t, double rotation, double sweep) in schedule) {
      // The third of the 494 cycles, except for zero, which is the start of the
      // first one.
      controller.value = t == 0 ? 0 : (2 + t) / 494;
      await tester.pump();

      final _PaintedIndicator painted = paintedIndicator(tester);
      expect(painted.rotation * 180 / math.pi, closeTo(rotation, 0.01), reason: 'rotation at $t');
      expect(
        (arcPositionAt(painted.track!, 0) - 4) / defaultRingLength,
        closeTo(sweep, 0.002),
        reason: 'sweep at $t',
      );
    }
  }, tags: 'reduced-web-test-set');

  testWidgets('Indeterminate wavy CircularProgressIndicator repeats itself after a cycle', (
    WidgetTester tester,
  ) async {
    // The default duration holds 494 cycles of about 5996 milliseconds each.
    final Duration cycle = CircularProgressIndicator.defaultAnimationDuration ~/ 494;
    expect(cycle.inMilliseconds, closeTo(6000, 5));

    await tester.pumpWidget(buildApp(const CircularProgressIndicator(shape: wavy)));
    final _PaintedIndicator first = paintedIndicator(tester);

    await tester.pump(cycle ~/ 2);
    final _PaintedIndicator halfWay = paintedIndicator(tester);
    await tester.pump(cycle - cycle ~/ 2);
    final _PaintedIndicator afterOneCycle = paintedIndicator(tester);

    // Half way through, the active indicator is at its longest.
    expect(lengthOf(halfWay.activeIndicator!), greaterThan(5 * lengthOf(first.activeIndicator!)));

    expect(cyclicDistance(afterOneCycle.rotation, first.rotation, 2 * math.pi), lessThan(0.001));
    // The track is what the active indicator leaves of the ring.
    expect(lengthOf(afterOneCycle.track!), closeTo(lengthOf(first.track!), 0.01));
  });

  testWidgets('Indeterminate wavy CircularProgressIndicator is driven by the given controller', (
    WidgetTester tester,
  ) async {
    final controller = AnimationController(vsync: tester, duration: const Duration(seconds: 10));
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      buildApp(CircularProgressIndicator(shape: wavy, controller: controller)),
    );
    final _PaintedIndicator first = paintedIndicator(tester);

    // The given controller is not running, so nothing moves.
    await tester.pump(const Duration(seconds: 1));
    expect(paintedIndicator(tester).rotation, first.rotation);

    // A tenth of the way into the first of the 494 cycles.
    controller.value = 0.1 / 494;
    await tester.pump();
    final _PaintedIndicator moved = paintedIndicator(tester);
    expect(cyclicDistance(moved.rotation, first.rotation, 2 * math.pi), greaterThan(0.1));
    expect(lengthOf(moved.activeIndicator!), greaterThan(lengthOf(first.activeIndicator!) + 1));

    // The same point of the next cycle.
    controller.value = 1.1 / 494;
    await tester.pump();
    final _PaintedIndicator repeated = paintedIndicator(tester);
    expect(cyclicDistance(repeated.rotation, moved.rotation, 2 * math.pi), lessThan(0.001));
    expect(lengthOf(repeated.activeIndicator!), closeTo(lengthOf(moved.activeIndicator!), 0.01));
  });

  testWidgets(
    'Indeterminate wavy CircularProgressIndicator is driven by the controller of the theme',
    (WidgetTester tester) async {
      final controller = AnimationController(vsync: tester, duration: const Duration(seconds: 10));
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        buildApp(
          ProgressIndicatorTheme(
            data: ProgressIndicatorThemeData(controller: controller),
            child: const CircularProgressIndicator(shape: wavy),
          ),
        ),
      );
      final double first = paintedIndicator(tester).rotation;

      await tester.pump(const Duration(seconds: 1));
      expect(paintedIndicator(tester).rotation, first);

      controller.value = 0.1 / 494;
      await tester.pump();
      expect(paintedIndicator(tester).rotation, isNot(first));
    },
  );

  testWidgets(
    'Determinate wavy CircularProgressIndicator does not repaint when the theme controller ticks',
    (WidgetTester tester) async {
      final controller = AnimationController(vsync: tester, duration: const Duration(seconds: 10));
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        buildApp(
          ProgressIndicatorTheme(
            data: ProgressIndicatorThemeData(controller: controller),
            child: halfIndicator,
          ),
        ),
      );
      final RenderObject renderObject = tester.renderObject(customPaint);

      controller.value = 0.5;
      expect(renderObject.debugNeedsPaint, isFalse);
    },
  );

  testWidgets('Wavy CircularProgressIndicator stops animating when tickers are disabled', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      buildApp(const TickerMode(enabled: false, child: CircularProgressIndicator(shape: wavy))),
    );
    final String first = describePaint(tester);

    await tester.pump(const Duration(milliseconds: 500));
    expect(describePaint(tester), first);
  });

  testWidgets('Wavy CircularProgressIndicator switches between determinate and indeterminate', (
    WidgetTester tester,
  ) async {
    // A determinate indicator doesn't wave at a value of 0.05.
    const Widget determinate = CircularProgressIndicator(value: 0.05, shape: wavy);

    await tester.pumpWidget(buildApp(determinate));
    expect(tester.hasRunningAnimations, isFalse);

    await tester.pumpWidget(buildApp(const CircularProgressIndicator(shape: wavy)));
    expect(tester.hasRunningAnimations, isTrue);

    await tester.pumpWidget(buildApp(determinate));
    // The wave takes 500 milliseconds to flatten.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump();
    expect(tester.hasRunningAnimations, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Wavy CircularProgressIndicator follows its valueColor', (WidgetTester tester) async {
    const red = Color(0xFFFF0000);
    const green = Color(0xFF00FF00);
    final controller = AnimationController(vsync: tester);
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      buildApp(
        CircularProgressIndicator(
          shape: wavy,
          value: 0.5,
          valueColor: controller.drive(ColorTween(begin: red, end: green)),
        ),
      ),
    );
    expect((paintedDrawCalls(tester)[1].$2[1] as Paint).color, isSameColorAs(red));

    controller.value = 1;
    await tester.pump();
    expect((paintedDrawCalls(tester)[1].$2[1] as Paint).color, isSameColorAs(green));
  });

  // The shapes and the drawing cache are reused across builds, so each property
  // has to invalidate them.
  testWidgets('Wavy CircularProgressIndicator repaints when its properties change', (
    WidgetTester tester,
  ) async {
    Widget build({
      Color? color,
      Color? backgroundColor,
      double size = 80,
      double? strokeWidth,
      double? strokeAlign,
      StrokeCap? strokeCap,
      double? trackGap,
      double value = 0.5,
    }) {
      return CircularProgressIndicator(
        shape: wavy,
        value: value,
        color: color,
        backgroundColor: backgroundColor,
        constraints: BoxConstraints.tightFor(width: size, height: size),
        strokeWidth: strokeWidth,
        strokeAlign: strokeAlign,
        strokeCap: strokeCap,
        trackGap: trackGap,
      );
    }

    // Changing a property of a mounted indicator has to repaint it, and to
    // paint exactly what a new indicator paints. A change of the size repaints
    // through the layout instead.
    Future<void> expectUpdate(
      String property,
      Widget before,
      Widget after, {
      bool repaints = true,
    }) async {
      await tester.pumpWidget(buildApp(before));
      final String painted = describePaint(tester);
      final CustomPainter painter = tester.widget<CustomPaint>(customPaint).painter!;

      await tester.pumpWidget(buildApp(after));
      expect(
        tester.widget<CustomPaint>(customPaint).painter!.shouldRepaint(painter),
        repaints,
        reason: property,
      );
      final String updated = describePaint(tester);
      expect(updated, isNot(painted), reason: property);

      await tester.pumpWidget(buildApp(KeyedSubtree(key: UniqueKey(), child: after)));
      expect(updated, describePaint(tester), reason: property);
    }

    await expectUpdate(
      'color',
      build(color: const Color(0xFF0000FF)),
      build(color: const Color(0xFF00FF00)),
    );
    await expectUpdate(
      'backgroundColor',
      build(backgroundColor: const Color(0xFFEEEEEE)),
      build(backgroundColor: const Color(0xFF999999)),
    );
    await expectUpdate('constraints', build(), build(size: 110), repaints: false);
    await expectUpdate('strokeWidth', build(strokeWidth: 4), build(strokeWidth: 12));
    await expectUpdate(
      'strokeAlign',
      build(strokeAlign: CircularProgressIndicator.strokeAlignInside),
      build(strokeAlign: CircularProgressIndicator.strokeAlignCenter),
    );
    await expectUpdate(
      'strokeCap',
      build(strokeCap: StrokeCap.butt),
      build(strokeCap: StrokeCap.round),
    );
    await expectUpdate('trackGap', build(trackGap: 2), build(trackGap: 14));
    await expectUpdate('value', build(), build(value: 0.7));
  });

  testWidgets('Wavy CircularProgressIndicator does not crash with zero values in the theme', (
    WidgetTester tester,
  ) async {
    // Lerping a length from or to a theme without one passes through zero.
    for (final data in const <ProgressIndicatorThemeData>[
      ProgressIndicatorThemeData(strokeWidth: 0),
      ProgressIndicatorThemeData(trackGap: 0),
    ]) {
      for (final child in const <Widget>[halfIndicator, CircularProgressIndicator(shape: wavy)]) {
        await tester.pumpWidget(
          buildApp(
            ProgressIndicatorTheme(
              data: data,
              child: KeyedSubtree(key: UniqueKey(), child: child),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 100));
        expect(tester.takeException(), isNull, reason: '$data');
      }
    }
  });

  testWidgets('Wavy CircularProgressIndicator does not crash with negative values', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      buildApp(
        const ProgressIndicatorTheme(
          data: ProgressIndicatorThemeData(strokeWidth: -1, trackGap: -1),
          child: halfIndicator,
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(
      buildApp(
        const CircularProgressIndicator(value: 0.5, shape: wavy, strokeWidth: -1, trackGap: -1),
      ),
    );
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Determinate wavy CircularProgressIndicator semantics', (WidgetTester tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();

    await tester.pumpWidget(
      buildApp(
        const CircularProgressIndicator(shape: wavy, value: 0.42, semanticsLabel: 'Loading'),
      ),
    );
    expect(
      tester.getSemantics(indicator),
      matchesSemantics(label: 'Loading', value: '42', minValue: '0', maxValue: '100'),
    );
    expect(tester.getSemantics(indicator).role, SemanticsRole.progressBar);

    await tester.pumpWidget(
      buildApp(
        const CircularProgressIndicator(
          shape: wavy,
          value: 0.42,
          semanticsLabel: 'Loading',
          semanticsValue: '40',
        ),
      ),
    );
    expect(
      tester.getSemantics(indicator),
      matchesSemantics(label: 'Loading', value: '40', minValue: '0', maxValue: '100'),
    );

    handle.dispose();
  });

  testWidgets('Indeterminate wavy CircularProgressIndicator semantics', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();

    await tester.pumpWidget(
      buildApp(const CircularProgressIndicator(shape: wavy, semanticsLabel: 'Loading')),
    );
    expect(tester.getSemantics(indicator), matchesSemantics(label: 'Loading'));
    expect(tester.getSemantics(indicator).role, SemanticsRole.loadingSpinner);

    handle.dispose();
  });

  testWidgets('Wavy CircularProgressIndicator clamps its semantics value', (
    WidgetTester tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();

    await tester.pumpWidget(buildApp(const CircularProgressIndicator(shape: wavy, value: 3)));
    expect(tester.getSemantics(indicator).value, '100');

    handle.dispose();
  });

  test('CircularProgressIndicator default debugFillProperties', () {
    final builder = DiagnosticPropertiesBuilder();
    const CircularProgressIndicator().debugFillProperties(builder);

    final List<String> description = builder.properties
        .where((DiagnosticsNode node) => !node.isFiltered(DiagnosticLevel.info))
        .map((DiagnosticsNode node) => node.toString())
        .toList();

    expect(description, <String>['<indeterminate>']);
  });

  test('CircularProgressIndicator implements debugFillProperties', () {
    final builder = DiagnosticPropertiesBuilder();
    const CircularProgressIndicator(value: 0.5, shape: wavy).debugFillProperties(builder);

    final List<String> description = builder.properties
        .where((DiagnosticsNode node) => !node.isFiltered(DiagnosticLevel.info))
        .map((DiagnosticsNode node) => node.toString())
        .toList();

    expect(description, <String>['50.0%', 'shape: ProgressIndicatorShape.wavy']);
  });

  // The default indicator, one with flat ends, and a larger one with a thicker
  // stroke.
  Widget buildGallery(double? value) {
    return buildApp(
      RepaintBoundary(
        child: ColoredBox(
          color: theme.colorScheme.surface,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 16,
              children: <Widget>[
                CircularProgressIndicator(shape: wavy, value: value),
                CircularProgressIndicator(shape: wavy, value: value, strokeCap: StrokeCap.butt),
                CircularProgressIndicator(
                  shape: wavy,
                  value: value,
                  constraints: const BoxConstraints.tightFor(width: 96, height: 96),
                  strokeWidth: 8,
                  trackGap: 8,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  for (final value in <double>[0.0, 0.01, 0.25, 0.5, 0.75, 0.97, 1.0]) {
    testWidgets('Determinate wavy CircularProgressIndicator golden at $value', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(buildGallery(value));

      await expectLater(
        find.byType(RepaintBoundary).last,
        matchesGoldenFile('circular_progress_indicator.wavy.determinate.$value.png'),
      );
    });
  }

  testWidgets('Determinate wavy CircularProgressIndicator golden with a moving wave', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(buildGallery(0.5));

    // The wave moves by its wavelength every second.
    var elapsedMs = 0;
    for (final ms in <int>[250, 500]) {
      await tester.pump(Duration(milliseconds: ms - elapsedMs));
      elapsedMs = ms;
      await expectLater(
        find.byType(RepaintBoundary).last,
        matchesGoldenFile('circular_progress_indicator.wavy.determinate.wave.${ms}ms.png'),
      );
    }
  });

  testWidgets('Indeterminate wavy CircularProgressIndicator golden', (WidgetTester tester) async {
    await tester.pumpWidget(buildGallery(null));

    // Captures the growth and the shrinking of the active indicator, and the
    // pauses between the quarter turns of its rotation.
    var elapsedMs = 0;
    for (final ms in <int>[0, 750, 1500, 2250, 3000, 4500]) {
      await tester.pump(Duration(milliseconds: ms - elapsedMs));
      elapsedMs = ms;
      await expectLater(
        find.byType(RepaintBoundary).last,
        matchesGoldenFile('circular_progress_indicator.wavy.indeterminate.${ms}ms.png'),
      );
    }
  });
}
