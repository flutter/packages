// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// reduced-test-set:
//   This file is run as part of a reduced test set in CI on Mac and Windows
//   machines.
@Tags(<String>['reduced-test-set'])
library;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('ProgressIndicatorThemeData copyWith, ==, hashCode, basics', () {
    expect(const ProgressIndicatorThemeData(), const ProgressIndicatorThemeData().copyWith());
    expect(
      const ProgressIndicatorThemeData().hashCode,
      const ProgressIndicatorThemeData().copyWith().hashCode,
    );
  });

  test('ProgressIndicatorThemeData lerp special cases', () {
    expect(ProgressIndicatorThemeData.lerp(null, null, 0), null);
    const data = ProgressIndicatorThemeData();
    expect(identical(ProgressIndicatorThemeData.lerp(data, data, 0.5), data), true);
  });

  test('ProgressIndicatorThemeData copyWith, ==, hashCode with the wave properties', () {
    const data = ProgressIndicatorThemeData(
      circularWaveAmplitude: 2.0,
      circularWavelength: 20.0,
      circularWaveSpeed: 30.0,
    );

    expect(data.copyWith(), data);
    expect(data.copyWith().hashCode, data.hashCode);
    expect(
      const ProgressIndicatorThemeData().copyWith(
        circularWaveAmplitude: 2.0,
        circularWavelength: 20.0,
        circularWaveSpeed: 30.0,
      ),
      data,
    );

    final variations = <ProgressIndicatorThemeData>[
      data.copyWith(circularWaveAmplitude: 3.0),
      data.copyWith(circularWavelength: 21.0),
      data.copyWith(circularWaveSpeed: 31.0),
    ];
    for (final variation in variations) {
      expect(variation, isNot(data));
      expect(variation.hashCode, isNot(data.hashCode));
    }
  });

  test('ProgressIndicatorThemeData lerps the wave properties', () {
    const a = ProgressIndicatorThemeData(
      circularWaveAmplitude: 2.0,
      circularWavelength: 20.0,
      circularWaveSpeed: 30.0,
    );
    const b = ProgressIndicatorThemeData(
      circularWaveAmplitude: 4.0,
      circularWavelength: 40.0,
      circularWaveSpeed: 10.0,
    );

    final ProgressIndicatorThemeData lerped = ProgressIndicatorThemeData.lerp(a, b, 0.25)!;
    expect(lerped.circularWaveAmplitude, 2.5);
    expect(lerped.circularWavelength, 25.0);
    expect(lerped.circularWaveSpeed, 25.0);

    // A wave property which only one of the themes has is switched half way
    // through, rather than lerped from or to zero.
    const none = ProgressIndicatorThemeData();
    for (final t in <double>[0.0, 0.25, 0.49]) {
      final ProgressIndicatorThemeData toSet = ProgressIndicatorThemeData.lerp(none, b, t)!;
      expect(toSet.circularWaveAmplitude, isNull);
      expect(toSet.circularWavelength, isNull);
      expect(toSet.circularWaveSpeed, isNull);

      final ProgressIndicatorThemeData toUnset = ProgressIndicatorThemeData.lerp(b, none, t)!;
      expect(toUnset.circularWaveAmplitude, 4.0);
      expect(toUnset.circularWavelength, 40.0);
      expect(toUnset.circularWaveSpeed, 10.0);
    }
    for (final t in <double>[0.5, 0.75, 1.0]) {
      final ProgressIndicatorThemeData toSet = ProgressIndicatorThemeData.lerp(none, b, t)!;
      expect(toSet.circularWaveAmplitude, 4.0);
      expect(toSet.circularWavelength, 40.0);
      expect(toSet.circularWaveSpeed, 10.0);

      final ProgressIndicatorThemeData toUnset = ProgressIndicatorThemeData.lerp(b, none, t)!;
      expect(toUnset.circularWaveAmplitude, isNull);
      expect(toUnset.circularWavelength, isNull);
      expect(toUnset.circularWaveSpeed, isNull);
    }

    final ProgressIndicatorThemeData fromNull = ProgressIndicatorThemeData.lerp(null, b, 0.75)!;
    expect(fromNull.circularWaveAmplitude, 4.0);
    expect(fromNull.circularWavelength, 40.0);
    expect(fromNull.circularWaveSpeed, 10.0);
  });

  testWidgets('ProgressIndicatorThemeData implements debugFillProperties', (
    WidgetTester tester,
  ) async {
    final builder = DiagnosticPropertiesBuilder();
    const ProgressIndicatorThemeData(
      color: Color(0XFF0000F1),
      linearTrackColor: Color(0XFF0000F2),
      linearMinHeight: 25.0,
      circularTrackColor: Color(0XFF0000F3),
      refreshBackgroundColor: Color(0XFF0000F4),
      borderRadius: BorderRadius.all(Radius.circular(8.0)),
      stopIndicatorColor: Color(0XFF0000F5),
      stopIndicatorRadius: 10.0,
      strokeWidth: 8.0,
      strokeAlign: BorderSide.strokeAlignOutside,
      strokeCap: StrokeCap.butt,
      constraints: BoxConstraints.tightFor(width: 80.0, height: 80.0),
      trackGap: 16.0,
      circularTrackPadding: EdgeInsets.all(12.0),
      circularWaveAmplitude: 2.0,
      circularWavelength: 20.0,
      circularWaveSpeed: 30.0,
      year2023: false,
    ).debugFillProperties(builder);

    final List<String> description = builder.properties
        .where((DiagnosticsNode node) => !node.isFiltered(DiagnosticLevel.info))
        .map((DiagnosticsNode node) => node.toString())
        .toList();

    expect(
      description,
      equalsIgnoringHashCodes(<String>[
        'color: Color(alpha: 1.0000, red: 0.0000, green: 0.0000, blue: 0.9451, colorSpace: ColorSpace.sRGB)',
        'linearTrackColor: Color(alpha: 1.0000, red: 0.0000, green: 0.0000, blue: 0.9490, colorSpace: ColorSpace.sRGB)',
        'linearMinHeight: 25.0',
        'circularTrackColor: Color(alpha: 1.0000, red: 0.0000, green: 0.0000, blue: 0.9529, colorSpace: ColorSpace.sRGB)',
        'refreshBackgroundColor: Color(alpha: 1.0000, red: 0.0000, green: 0.0000, blue: 0.9569, colorSpace: ColorSpace.sRGB)',
        'borderRadius: BorderRadius.circular(8.0)',
        'stopIndicatorColor: Color(alpha: 1.0000, red: 0.0000, green: 0.0000, blue: 0.9608, colorSpace: ColorSpace.sRGB)',
        'stopIndicatorRadius: 10.0',
        'strokeWidth: 8.0',
        'strokeAlign: 1.0',
        'strokeCap: StrokeCap.butt',
        'constraints: BoxConstraints(w=80.0, h=80.0)',
        'trackGap: 16.0',
        'circularTrackPadding: EdgeInsets.all(12.0)',
        'circularWaveAmplitude: 2.0',
        'circularWavelength: 20.0',
        'circularWaveSpeed: 30.0',
        'year2023: false',
      ]),
    );
  });

  testWidgets('Can theme LinearProgressIndicator using ProgressIndicatorTheme', (
    WidgetTester tester,
  ) async {
    const color = Color(0XFF00FF00);
    const linearTrackColor = Color(0XFFFF0000);
    const linearMinHeight = 25.0;
    const borderRadius = 8.0;
    final theme = ThemeData(
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: color,
        linearTrackColor: linearTrackColor,
        linearMinHeight: linearMinHeight,
        borderRadius: BorderRadius.all(Radius.circular(borderRadius)),
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: const Scaffold(
          body: Center(child: SizedBox(width: 200.0, child: LinearProgressIndicator(value: 0.5))),
        ),
      ),
    );

    expect(
      find.byType(LinearProgressIndicator),
      paints
        // Track.
        ..rrect(
          rrect: RRect.fromLTRBR(
            0.0,
            0.0,
            200.0,
            linearMinHeight,
            const Radius.circular(borderRadius),
          ),
          color: linearTrackColor,
        )
        // Active indicator.
        ..rrect(
          rrect: RRect.fromLTRBR(
            0.0,
            0.0,
            100.0,
            linearMinHeight,
            const Radius.circular(borderRadius),
          ),
          color: color,
        ),
    );
  });

  testWidgets('Can theme LinearProgressIndicator when year2023 to false', (
    WidgetTester tester,
  ) async {
    const color = Color(0XFF00FF00);
    const linearTrackColor = Color(0XFFFF0000);
    const linearMinHeight = 25.0;
    const borderRadius = 8.0;
    const stopIndicatorColor = Color(0XFF0000FF);
    const stopIndicatorRadius = 10.0;
    const trackGap = 16.0;
    final theme = ThemeData(
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: color,
        linearTrackColor: linearTrackColor,
        linearMinHeight: linearMinHeight,
        borderRadius: BorderRadius.all(Radius.circular(borderRadius)),
        stopIndicatorColor: stopIndicatorColor,
        stopIndicatorRadius: stopIndicatorRadius,
        trackGap: trackGap,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: const Scaffold(
          body: Center(
            child: SizedBox(
              width: 200.0,
              child: LinearProgressIndicator(year2023: false, value: 0.5),
            ),
          ),
        ),
      ),
    );

    expect(
      find.byType(LinearProgressIndicator),
      paints
        // Track.
        ..rrect(
          rrect: RRect.fromLTRBR(
            100.0 + trackGap,
            0.0,
            200.0,
            linearMinHeight,
            const Radius.circular(borderRadius),
          ),
          color: linearTrackColor,
        )
        // Stop indicator.
        ..circle(x: 187.5, y: 12.5, radius: stopIndicatorRadius, color: stopIndicatorColor)
        // Active indicator.
        ..rrect(
          rrect: RRect.fromLTRBR(
            0.0,
            0.0,
            100.0,
            linearMinHeight,
            const Radius.circular(borderRadius),
          ),
          color: color,
        ),
    );
  });

  testWidgets(
    'Local ProgressIndicatorTheme takes precedence over inherited ProgressIndicatorTheme',
    (WidgetTester tester) async {
      const color = Color(0XFFFF00FF);
      const linearTrackColor = Color(0XFF00FFFF);
      const linearMinHeight = 20.0;
      const borderRadius = 6.0;
      const stopIndicatorColor = Color(0XFFFFFF00);
      const stopIndicatorRadius = 8.0;
      const trackGap = 12.0;
      final theme = ThemeData(
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          color: Color(0XFF00FF00),
          linearTrackColor: Color(0XFFFF0000),
          linearMinHeight: 25.0,
          borderRadius: BorderRadius.all(Radius.circular(8.0)),
          stopIndicatorColor: Color(0XFF0000FF),
          stopIndicatorRadius: 10.0,
          trackGap: 16.0,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: Center(
              child: ProgressIndicatorTheme(
                data: ProgressIndicatorThemeData(
                  color: color,
                  linearTrackColor: linearTrackColor,
                  linearMinHeight: linearMinHeight,
                  borderRadius: BorderRadius.all(Radius.circular(borderRadius)),
                  stopIndicatorColor: stopIndicatorColor,
                  stopIndicatorRadius: stopIndicatorRadius,
                  trackGap: trackGap,
                ),
                child: SizedBox(width: 200.0, child: LinearProgressIndicator(value: 0.5)),
              ),
            ),
          ),
        ),
      );

      expect(
        find.byType(LinearProgressIndicator),
        paints
          // Track.
          ..rrect(
            rrect: RRect.fromLTRBR(
              0.0,
              0.0,
              200.0,
              linearMinHeight,
              const Radius.circular(borderRadius),
            ),
            color: linearTrackColor,
          )
          // Active indicator.
          ..rrect(
            rrect: RRect.fromLTRBR(
              0.0,
              0.0,
              100.0,
              linearMinHeight,
              const Radius.circular(borderRadius),
            ),
            color: color,
          ),
      );
    },
  );

  testWidgets('Can theme CircularProgressIndicator using ProgressIndicatorTheme', (
    WidgetTester tester,
  ) async {
    const color = Color(0XFFFF0000);
    const circularTrackColor = Color(0XFF0000FF);
    const strokeWidth = 8.0;
    const double strokeAlign = BorderSide.strokeAlignOutside;
    const StrokeCap strokeCap = StrokeCap.butt;
    const constraints = BoxConstraints.tightFor(width: 80.0, height: 80.0);
    const padding = EdgeInsets.all(14.0);
    final theme = ThemeData(
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: color,
        circularTrackColor: circularTrackColor,
        strokeWidth: strokeWidth,
        strokeAlign: strokeAlign,
        strokeCap: strokeCap,
        constraints: constraints,
        circularTrackPadding: padding,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: const Scaffold(body: Center(child: CircularProgressIndicator(value: 0.5))),
      ),
    );

    expect(
      tester.getSize(find.byType(CircularProgressIndicator)),
      equals(
        Size(constraints.maxWidth + padding.horizontal, constraints.maxHeight + padding.vertical),
      ),
    );
    expect(
      find.byType(CircularProgressIndicator),
      paints
        // Track.
        ..arc(color: circularTrackColor, strokeWidth: strokeWidth, strokeCap: strokeCap)
        // Active indicator.
        ..arc(color: color, strokeWidth: strokeWidth, strokeCap: strokeCap),
    );
    await expectLater(
      find.byType(CircularProgressIndicator),
      matchesGoldenFile('circular_progress_indicator_theme.png'),
    );
  });

  testWidgets('Can theme CircularProgressIndicator when year2023 to false', (
    WidgetTester tester,
  ) async {
    const color = Color(0XFFFF0000);
    const circularTrackColor = Color(0XFF0000FF);
    const strokeWidth = 8.0;
    const double strokeAlign = BorderSide.strokeAlignOutside;
    const StrokeCap strokeCap = StrokeCap.butt;
    const constraints = BoxConstraints.tightFor(width: 80.0, height: 80.0);
    const trackGap = 12.0;
    const padding = EdgeInsets.all(18.0);
    final theme = ThemeData(
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: color,
        circularTrackColor: circularTrackColor,
        strokeWidth: strokeWidth,
        strokeAlign: strokeAlign,
        strokeCap: strokeCap,
        constraints: constraints,
        trackGap: trackGap,
        circularTrackPadding: padding,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: const Scaffold(
          body: Center(child: CircularProgressIndicator(year2023: false, value: 0.5)),
        ),
      ),
    );

    final Size indicatorBoxSize = tester.getSize(
      find.descendant(
        of: find.byType(CircularProgressIndicator),
        matching: find.byType(ConstrainedBox),
      ),
    );
    expect(indicatorBoxSize, constraints.biggest);
    expect(
      tester.getSize(find.byType(CircularProgressIndicator)),
      equals(
        Size(
          indicatorBoxSize.width + padding.horizontal,
          indicatorBoxSize.height + padding.vertical,
        ),
      ),
    );
    expect(
      find.byType(CircularProgressIndicator),
      paints
        // Track.
        ..arc(color: circularTrackColor, strokeWidth: strokeWidth, strokeCap: strokeCap)
        // Active indicator.
        ..arc(color: color, strokeWidth: strokeWidth, strokeCap: strokeCap),
    );
    await expectLater(
      find.byType(CircularProgressIndicator),
      matchesGoldenFile('circular_progress_indicator_theme_year2023_false.png'),
    );
  });

  testWidgets(
    'CircularProgressIndicator.year2023 set to false and provided circularTrackColor does not throw exception',
    (WidgetTester tester) async {
      const circularTrackColor = Color(0XFF0000FF);
      final theme = ThemeData(
        progressIndicatorTheme: const ProgressIndicatorThemeData(
          circularTrackColor: circularTrackColor,
          year2023: false,
        ),
      );

      await tester.pumpWidget(
        Theme(
          data: theme,
          child: const Center(child: CircularProgressIndicator()),
        ),
      );

      expect(tester.takeException(), null);
    },
  );

  testWidgets(
    'Opt into 2024 CircularProgressIndicator appearance with ProgressIndicatorThemeData.year2023',
    (WidgetTester tester) async {
      final theme = ThemeData(
        progressIndicatorTheme: const ProgressIndicatorThemeData(year2023: false),
      );
      const EdgeInsetsGeometry padding = EdgeInsets.all(4.0);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(body: Center(child: CircularProgressIndicator(value: 0.5))),
        ),
      );

      final Size indicatorBoxSize = tester.getSize(
        find.descendant(
          of: find.byType(CircularProgressIndicator),
          matching: find.byType(ConstrainedBox),
        ),
      );
      expect(
        tester.getSize(find.byType(CircularProgressIndicator)),
        equals(
          Size(
            indicatorBoxSize.width + padding.horizontal,
            indicatorBoxSize.height + padding.vertical,
          ),
        ),
      );
      expect(
        find.byType(CircularProgressIndicator),
        paints
          // Track.
          ..arc(
            rect: const Rect.fromLTRB(2.0, 2.0, 38.0, 38.0),
            color: theme.colorScheme.secondaryContainer,
            strokeWidth: 4.0,
            strokeCap: StrokeCap.round,
            style: PaintingStyle.stroke,
          )
          // Active indicator.
          ..arc(
            rect: const Rect.fromLTRB(2.0, 2.0, 38.0, 38.0),
            color: theme.colorScheme.primary,
            strokeWidth: 4.0,
            strokeCap: StrokeCap.round,
            style: PaintingStyle.stroke,
          ),
      );
      await expectLater(
        find.byType(CircularProgressIndicator),
        matchesGoldenFile('circular_progress_indicator_theme_opt_into_2024.png'),
      );
    },
  );

  testWidgets('CircularProgressIndicator.year2023 overrides ProgressIndicatorThemeData.year2023', (
    WidgetTester tester,
  ) async {
    final theme = ThemeData(
      progressIndicatorTheme: const ProgressIndicatorThemeData(year2023: false),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: const Scaffold(
          body: Center(child: CircularProgressIndicator(year2023: true, value: 0.5)),
        ),
      ),
    );

    final Size indicatorBoxSize = tester.getSize(
      find.descendant(
        of: find.byType(CircularProgressIndicator),
        matching: find.byType(ConstrainedBox),
      ),
    );
    expect(tester.getSize(find.byType(CircularProgressIndicator)), equals(indicatorBoxSize));
    expect(
      find.byType(CircularProgressIndicator),
      paints
        // Active indicator.
        ..arc(
          rect: const Rect.fromLTRB(-0.0, -0.0, 36.0, 36.0),
          color: theme.colorScheme.primary,
          strokeWidth: 4.0,
          style: PaintingStyle.stroke,
        ),
    );
    await expectLater(
      find.byType(CircularProgressIndicator),
      matchesGoldenFile('circular_progress_indicator_theme_opt_into_2024_override.png'),
    );
  });

  testWidgets(
    'Opt into 2024 LinearProgressIndicator appearance with ProgressIndicatorThemeData.year2023',
    (WidgetTester tester) async {
      final theme = ThemeData(
        progressIndicatorTheme: const ProgressIndicatorThemeData(year2023: false),
      );
      const defaultTrackGap = 4.0;
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: const Scaffold(
            body: SizedBox(width: 200.0, child: LinearProgressIndicator(value: 0.5)),
          ),
        ),
      );

      expect(
        find.byType(LinearProgressIndicator),
        paints
          // Track.
          ..rrect(
            rrect: RRect.fromLTRBR(
              100.0 + defaultTrackGap,
              0.0,
              200.0,
              4.0,
              const Radius.circular(2.0),
            ),
            color: theme.colorScheme.secondaryContainer,
          )
          // Stop indicator.
          ..circle(x: 198.0, y: 2.0, radius: 2.0, color: theme.colorScheme.primary)
          // Active track.
          ..rrect(
            rrect: RRect.fromLTRBR(0.0, 0.0, 100.0, 4.0, const Radius.circular(2.0)),
            color: theme.colorScheme.primary,
          ),
      );
    },
  );

  testWidgets('LinearProgressIndicator.year2023 overrides ProgressIndicatorThemeData.year2023', (
    WidgetTester tester,
  ) async {
    final theme = ThemeData(
      progressIndicatorTheme: const ProgressIndicatorThemeData(year2023: false),
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: const Scaffold(
          body: SizedBox(width: 200.0, child: LinearProgressIndicator(year2023: true, value: 0.5)),
        ),
      ),
    );

    expect(
      find.byType(LinearProgressIndicator),
      paints
        // Track.
        ..rect(
          rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 4.0),
          color: theme.colorScheme.secondaryContainer,
        )
        // Active track.
        ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 100.0, 4.0), color: theme.colorScheme.primary),
    );
  });

  testWidgets('LinearProgressIndicator reflects the value of the theme controller', (
    WidgetTester tester,
  ) async {
    Widget buildApp({
      AnimationController? widgetController,
      AnimationController? indicatorThemeController,
      AnimationController? globalThemeController,
    }) {
      return MaterialApp(
        home: Material(
          child: Center(
            child: Theme(
              data: ThemeData(
                progressIndicatorTheme: ProgressIndicatorThemeData(
                  controller: globalThemeController,
                ),
              ),
              child: ProgressIndicatorTheme(
                data: ProgressIndicatorThemeData(controller: indicatorThemeController),
                child: SizedBox(
                  width: 200.0,
                  child: LinearProgressIndicator(controller: widgetController),
                ),
              ),
            ),
          ),
        ),
      );
    }

    void expectProgressAt({required double left, required double right}) {
      final PaintPattern expectedPaints = paints;
      if (right < 200) {
        // Right track
        expectedPaints.rect(rect: Rect.fromLTRB(right, 0.0, 200, 4.0));
      }
      expectedPaints.rect(rect: Rect.fromLTRB(left, 0.0, right, 4.0));
      if (left > 0) {
        // Left track
        expectedPaints.rect(rect: Rect.fromLTRB(0, 0.0, left, 4.0));
      }
      expect(find.byType(LinearProgressIndicator), expectedPaints);
    }

    await tester.pumpWidget(buildApp());
    await tester.pump(const Duration(milliseconds: 500));
    expectProgressAt(left: 16.028758883476257, right: 141.07513427734375);

    final globalThemeController = AnimationController(vsync: tester, value: 0.1);
    addTearDown(globalThemeController.dispose);
    await tester.pumpWidget(buildApp(globalThemeController: globalThemeController));
    expectProgressAt(left: 0.0, right: 37.14974820613861);

    final indicatorThemeController = AnimationController(vsync: tester, value: 0.5);
    addTearDown(indicatorThemeController.dispose);
    await tester.pumpWidget(
      buildApp(
        globalThemeController: globalThemeController,
        indicatorThemeController: indicatorThemeController,
      ),
    );
    expectProgressAt(left: 127.79541015625, right: 200.0);

    final widgetController = AnimationController(vsync: tester, value: 0.8);
    addTearDown(widgetController.dispose);
    await tester.pumpWidget(
      buildApp(
        globalThemeController: globalThemeController,
        indicatorThemeController: indicatorThemeController,
        widgetController: widgetController,
      ),
    );
    expectProgressAt(left: 98.24226796627045, right: 181.18448555469513);
  });

  testWidgets('CircularProgressIndicator reflects the value of the theme controller', (
    WidgetTester tester,
  ) async {
    Widget buildApp({
      AnimationController? widgetController,
      AnimationController? indicatorThemeController,
      AnimationController? globalThemeController,
    }) {
      return MaterialApp(
        home: Material(
          child: Center(
            child: Theme(
              data: ThemeData(
                progressIndicatorTheme: ProgressIndicatorThemeData(
                  color: Colors.black,
                  linearTrackColor: Colors.green,
                  controller: globalThemeController,
                ),
              ),
              child: ProgressIndicatorTheme(
                data: ProgressIndicatorThemeData(controller: indicatorThemeController),
                child: SizedBox(
                  width: 200.0,
                  child: CircularProgressIndicator(controller: widgetController),
                ),
              ),
            ),
          ),
        ),
      );
    }

    void expectProgressAt({required double start, required double sweep}) {
      expect(
        find.byType(CircularProgressIndicator),
        paints..arc(startAngle: start, sweepAngle: sweep),
      );
    }

    await tester.pumpWidget(buildApp());
    await tester.pump(const Duration(milliseconds: 500));
    expectProgressAt(start: 0.43225767465697107, sweep: 4.52182126629162);

    final globalThemeController = AnimationController(vsync: tester, value: 0.1);
    addTearDown(globalThemeController.dispose);
    await tester.pumpWidget(buildApp(globalThemeController: globalThemeController));
    expectProgressAt(start: 0.628318530718057, sweep: 2.8904563625380906);

    final indicatorThemeController = AnimationController(vsync: tester, value: 0.5);
    addTearDown(indicatorThemeController.dispose);
    await tester.pumpWidget(
      buildApp(
        globalThemeController: globalThemeController,
        indicatorThemeController: indicatorThemeController,
      ),
    );
    expectProgressAt(start: 1.5707963267948966, sweep: 0.001);

    final widgetController = AnimationController(vsync: tester, value: 0.8);
    addTearDown(widgetController.dispose);
    await tester.pumpWidget(
      buildApp(
        globalThemeController: globalThemeController,
        indicatorThemeController: indicatorThemeController,
        widgetController: widgetController,
      ),
    );
    expectProgressAt(start: 2.520489337828999, sweep: 4.076855234710353);
  });
}
