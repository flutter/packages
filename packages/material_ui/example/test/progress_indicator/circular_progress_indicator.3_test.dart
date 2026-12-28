// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_ui_examples/progress_indicator/circular_progress_indicator.3.dart'
    as example;

void main() {
  testWidgets('Shows indeterminate and determinate wavy indicators', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const example.WavyProgressIndicatorExampleApp());

    expect(find.bySemanticsLabel('Loading'), findsNWidgets(2));
    expect(find.bySemanticsLabel('Progress'), findsNWidgets(2));

    final Iterable<CircularProgressIndicator> indicators = tester
        .widgetList<CircularProgressIndicator>(
          find.byType(CircularProgressIndicator),
        );
    expect(
      indicators.map((CircularProgressIndicator indicator) => indicator.value),
      <double?>[null, null, 0.5, 0.5],
    );

    // The indeterminate indicators keep animating.
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pump(const Duration(seconds: 1));
    expect(tester.hasRunningAnimations, isTrue);
  });

  testWidgets('The slider sets the value of the determinate indicators', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const example.WavyProgressIndicatorExampleApp());

    final Finder slider = find.byType(Slider);
    await tester.tapAt(tester.getTopLeft(slider) + const Offset(30.0, 10.0));
    await tester.pump();

    final double value = tester.widget<Slider>(slider).value;
    expect(value, lessThan(0.5));

    final List<CircularProgressIndicator> determinate = tester
        .widgetList<CircularProgressIndicator>(
          find.byType(CircularProgressIndicator),
        )
        .where(
          (CircularProgressIndicator indicator) =>
              indicator.semanticsLabel == 'Progress',
        )
        .toList();
    expect(determinate, hasLength(2));
    for (final indicator in determinate) {
      expect(indicator.value, value);
    }
  });
}
