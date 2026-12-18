// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:cupertino_ui/src/liquid_glass/style_variant.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('StyleVariant supports primitive equality and toString', () {
    const variants = <StyleVariant>{StyleVariant.cupertino27};
    expect(variants.contains(StyleVariant.cupertino27), isTrue);
    expect(StyleVariant.cupertino27.toString(), 'StyleVariant.cupertino27');
  });

  testWidgets('StyleVariantScope.of returns the ambient StyleVariant', (WidgetTester tester) async {
    StyleVariant? resolved;

    await tester.pumpWidget(
      StyleVariantScope(
        variant: StyleVariant.cupertino27,
        child: Builder(
          builder: (BuildContext context) {
            resolved = StyleVariantScope.of(context);
            return const SizedBox();
          },
        ),
      ),
    );

    expect(resolved, StyleVariant.cupertino27);
  });

  testWidgets('StyleVariantScope.of throws FlutterError when missing', (WidgetTester tester) async {
    await tester.pumpWidget(
      Builder(
        builder: (BuildContext context) {
          StyleVariantScope.of(context);
          return const SizedBox();
        },
      ),
    );

    final dynamic exception = tester.takeException();
    expect(exception, isFlutterError);
    expect(exception.toString(), contains('No StyleVariantScope widget found.'));
    expect(exception.toString(), contains('StyleVariantScope(variant: StyleVariant.cupertino27'));
  });

  testWidgets('StyleVariantScope.maybeOf returns null when missing and variant when present', (
    WidgetTester tester,
  ) async {
    StyleVariant? resolved;

    await tester.pumpWidget(
      Builder(
        builder: (BuildContext context) {
          resolved = StyleVariantScope.maybeOf(context);
          return const SizedBox();
        },
      ),
    );
    expect(resolved, isNull);

    await tester.pumpWidget(
      StyleVariantScope(
        variant: StyleVariant.cupertino27,
        child: Builder(
          builder: (BuildContext context) {
            resolved = StyleVariantScope.maybeOf(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(resolved, StyleVariant.cupertino27);
  });

  testWidgets('StyleVariantScope does not notify dependents when rebuilt with the same variant', (
    WidgetTester tester,
  ) async {
    var buildCount = 0;

    final Widget child = Builder(
      builder: (BuildContext context) {
        buildCount += 1;
        StyleVariantScope.of(context);
        return const SizedBox();
      },
    );

    await tester.pumpWidget(StyleVariantScope(variant: StyleVariant.cupertino27, child: child));
    expect(buildCount, 1);

    await tester.pumpWidget(StyleVariantScope(variant: StyleVariant.cupertino27, child: child));
    expect(buildCount, 1);
  });

  testWidgets('StyleVariantScope is captured by InheritedTheme.capture', (
    WidgetTester tester,
  ) async {
    StyleVariant? capturedVariant;

    await tester.pumpWidget(
      CupertinoApp(
        home: StyleVariantScope(
          variant: StyleVariant.cupertino27,
          child: Builder(
            builder: (BuildContext context) {
              return CupertinoButton(
                onPressed: () {
                  final NavigatorState navigator = Navigator.of(context);
                  final CapturedThemes themes = InheritedTheme.capture(
                    from: context,
                    to: navigator.context,
                  );
                  navigator.push(
                    CupertinoPageRoute<void>(
                      builder: (BuildContext routeContext) {
                        return themes.wrap(
                          Builder(
                            builder: (BuildContext innerContext) {
                              capturedVariant = StyleVariantScope.of(innerContext);
                              return const SizedBox();
                            },
                          ),
                        );
                      },
                    ),
                  );
                },
                child: const Text('Push'),
              );
            },
          ),
        ),
      ),
    );

    await tester.tap(find.text('Push'));
    await tester.pumpAndSettle();

    expect(capturedVariant, StyleVariant.cupertino27);
  });

  test('StyleVariantScope implements debugFillProperties', () {
    final builder = DiagnosticPropertiesBuilder();
    const StyleVariantScope(
      variant: StyleVariant.cupertino27,
      child: SizedBox(),
    ).debugFillProperties(builder);

    final List<String> description = builder.properties
        .where((DiagnosticsNode node) => !node.isFiltered(DiagnosticLevel.info))
        .map((DiagnosticsNode node) => node.toString())
        .toList();

    expect(description, <String>['variant: StyleVariant.cupertino27']);
  });
}
