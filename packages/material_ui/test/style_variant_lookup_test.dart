// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_ui/src/style_variant_lookup.dart';

class _TestTheme extends InheritedWidget {
  const _TestTheme({required this.variant, required super.child});

  final StyleVariant? variant;

  @override
  bool updateShouldNotify(_TestTheme oldWidget) => variant != oldWidget.variant;
}

void main() {
  late StyleVariant resolved;

  Widget probe() {
    return Builder(
      builder: (BuildContext context) {
        resolved = resolveStyleVariant<_TestTheme>(
          context,
          inheritedComponentVariant: (_TestTheme theme) => theme.variant,
          themeDataComponentVariant: (ThemeData theme) => theme.iconButtonTheme.variant,
        );
        return const SizedBox();
      },
    );
  }

  testWidgets('defaults to material3', (WidgetTester tester) async {
    await tester.pumpWidget(Theme(data: ThemeData(), child: probe()));
    expect(resolved, StyleVariant.material3);
  });

  testWidgets('falls back to the ThemeData variant', (WidgetTester tester) async {
    await tester.pumpWidget(
      Theme(
        data: ThemeData(
          iconButtonTheme: const IconButtonThemeData(variant: StyleVariant.material3Expressive),
        ),
        child: probe(),
      ),
    );
    expect(resolved, StyleVariant.material3Expressive);
  });

  testWidgets('the closest non-null variant wins', (WidgetTester tester) async {
    await tester.pumpWidget(
      Theme(
        data: ThemeData(),
        child: _TestTheme(
          variant: StyleVariant.material3Expressive,
          child: _TestTheme(variant: null, child: probe()),
        ),
      ),
    );
    expect(resolved, StyleVariant.material3Expressive);

    await tester.pumpWidget(
      Theme(
        data: ThemeData(),
        child: _TestTheme(
          variant: StyleVariant.material3Expressive,
          child: _TestTheme(variant: StyleVariant.material3, child: probe()),
        ),
      ),
    );
    expect(resolved, StyleVariant.material3);
  });

  testWidgets('an enclosing component theme takes precedence over a closer Theme', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      Theme(
        data: ThemeData(),
        child: _TestTheme(
          variant: StyleVariant.material3,
          child: Theme(
            data: ThemeData(
              iconButtonTheme: const IconButtonThemeData(variant: StyleVariant.material3Expressive),
            ),
            child: probe(),
          ),
        ),
      ),
    );
    expect(resolved, StyleVariant.material3);
  });

  testWidgets('rebuilds when a closer theme without a variant gets one', (
    WidgetTester tester,
  ) async {
    Widget build(StyleVariant? innerVariant) {
      return Theme(
        data: ThemeData(),
        child: _TestTheme(
          variant: StyleVariant.material3,
          child: _TestTheme(variant: innerVariant, child: const _Probe()),
        ),
      );
    }

    await tester.pumpWidget(build(null));
    expect(_Probe.lastResolved, StyleVariant.material3);

    // The inner theme didn't provide the variant, but the lookup visited it,
    // so the probe must rebuild when it changes.
    await tester.pumpWidget(build(StyleVariant.material3Expressive));
    expect(_Probe.lastResolved, StyleVariant.material3Expressive);
  });

  testWidgets('rebuilds when an outer theme that provides the variant changes', (
    WidgetTester tester,
  ) async {
    Widget build(StyleVariant outerVariant) {
      return Theme(
        data: ThemeData(),
        child: _TestTheme(
          variant: outerVariant,
          child: const _TestTheme(variant: null, child: _Probe()),
        ),
      );
    }

    await tester.pumpWidget(build(StyleVariant.material3));
    expect(_Probe.lastResolved, StyleVariant.material3);

    await tester.pumpWidget(build(StyleVariant.material3Expressive));
    expect(_Probe.lastResolved, StyleVariant.material3Expressive);
  });
}

// A const probe, so that it is only rebuilt when one of its dependencies
// changes.
class _Probe extends StatelessWidget {
  const _Probe();

  static StyleVariant? lastResolved;

  @override
  Widget build(BuildContext context) {
    lastResolved = resolveStyleVariant<_TestTheme>(
      context,
      inheritedComponentVariant: (_TestTheme theme) => theme.variant,
      themeDataComponentVariant: (ThemeData theme) => theme.iconButtonTheme.variant,
    );
    return const SizedBox();
  }
}
