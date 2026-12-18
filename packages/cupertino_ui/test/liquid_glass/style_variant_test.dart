// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:cupertino_ui/src/liquid_glass/style_variant.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

// Reference pattern for future Liquid Glass component themes:
// 1. Extend StatelessWidget (not InheritedTheme directly).
// 2. Wrap child in an internal InheritedTheme for style properties.
// 3. Wrap in ComponentStyleVariantScope<ThisTheme> only when data.variant != null.
// 4. Resolve variant lazily via ComponentStyleVariantScope.of<ThisTheme>(context).
@immutable
class _MockButtonThemeData {
  const _MockButtonThemeData({this.color, this.variant});

  final Color? color;
  final StyleVariant? variant;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is _MockButtonThemeData && other.color == color && other.variant == variant;

  @override
  int get hashCode => Object.hash(color, variant);
}

class _InheritedMockButtonTheme extends InheritedTheme {
  const _InheritedMockButtonTheme({required this.data, required super.child});

  final _MockButtonThemeData data;

  @override
  Widget wrap(BuildContext context, Widget child) {
    return _InheritedMockButtonTheme(data: data, child: child);
  }

  @override
  bool updateShouldNotify(_InheritedMockButtonTheme oldWidget) => data != oldWidget.data;
}

class _MockButtonTheme extends StatelessWidget {
  const _MockButtonTheme({required this.data, required this.child});

  final _MockButtonThemeData data;
  final Widget child;

  static _MockButtonThemeData of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_InheritedMockButtonTheme>()?.data ??
        const _MockButtonThemeData();
  }

  static StyleVariant variantOf(BuildContext context) {
    return ComponentStyleVariantScope.of<_MockButtonTheme>(context);
  }

  @override
  Widget build(BuildContext context) {
    Widget result = _InheritedMockButtonTheme(data: data, child: child);
    if (data.variant != null) {
      result = ComponentStyleVariantScope<_MockButtonTheme>(variant: data.variant!, child: result);
    }
    return result;
  }
}

class _MockSwitchTheme extends StatelessWidget {
  const _MockSwitchTheme({required this.child});

  final Widget child;

  static StyleVariant variantOf(BuildContext context) {
    return ComponentStyleVariantScope.of<_MockSwitchTheme>(context);
  }

  @override
  Widget build(BuildContext context) => child;
}

void main() {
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

  testWidgets('StyleVariantScope is captured by InheritedTheme.captureAll', (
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
                  Navigator.of(context).push(
                    CupertinoPageRoute<void>(
                      builder: (BuildContext routeContext) {
                        return InheritedTheme.captureAll(
                          context,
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

  testWidgets('Component theme falls back to global StyleVariantScope', (
    WidgetTester tester,
  ) async {
    StyleVariant? resolved;

    await tester.pumpWidget(
      StyleVariantScope(
        variant: StyleVariant.cupertino27,
        child: Builder(
          builder: (BuildContext context) {
            resolved = _MockButtonTheme.variantOf(context);
            return const SizedBox();
          },
        ),
      ),
    );

    expect(resolved, StyleVariant.cupertino27);
  });

  testWidgets('Nested style-only component theme preserves outer component variant', (
    WidgetTester tester,
  ) async {
    StyleVariant? resolvedVariant;
    Color? resolvedColor;

    // Regression test for the nested-theme pattern from
    // https://github.com/flutter/flutter/issues/194414.
    // No global StyleVariantScope: proves the inner style-only theme does not
    // drop the outer component theme's variant.
    await tester.pumpWidget(
      _MockButtonTheme(
        data: const _MockButtonThemeData(variant: StyleVariant.cupertino27),
        child: _MockButtonTheme(
          data: const _MockButtonThemeData(color: Color(0xFFFF0000)),
          child: Builder(
            builder: (BuildContext context) {
              resolvedVariant = _MockButtonTheme.variantOf(context);
              resolvedColor = _MockButtonTheme.of(context).color;
              return const SizedBox();
            },
          ),
        ),
      ),
    );

    expect(resolvedVariant, StyleVariant.cupertino27);
    expect(resolvedColor, const Color(0xFFFF0000));
  });

  testWidgets(
    'InheritedTheme.captureAll preserves outer component variant across an inner style-only theme',
    (WidgetTester tester) async {
      StyleVariant? capturedVariant;
      Color? capturedColor;

      // Regression test for the route-capture pattern from
      // https://github.com/flutter/flutter/issues/196177.
      // No global StyleVariantScope: proves InheritedTheme.captureAll keeps the
      // outer ComponentStyleVariantScope even when a closer theme omits variant.
      await tester.pumpWidget(
        CupertinoApp(
          home: _MockButtonTheme(
            data: const _MockButtonThemeData(variant: StyleVariant.cupertino27),
            child: _MockButtonTheme(
              data: const _MockButtonThemeData(color: Color(0xFFFF0000)),
              child: Builder(
                builder: (BuildContext context) {
                  return CupertinoButton(
                    onPressed: () {
                      Navigator.of(context).push(
                        CupertinoPageRoute<void>(
                          builder: (BuildContext routeContext) {
                            return InheritedTheme.captureAll(
                              context,
                              Builder(
                                builder: (BuildContext innerContext) {
                                  capturedVariant = _MockButtonTheme.variantOf(innerContext);
                                  capturedColor = _MockButtonTheme.of(innerContext).color;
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
        ),
      );

      await tester.tap(find.text('Push'));
      await tester.pumpAndSettle();

      expect(capturedVariant, StyleVariant.cupertino27);
      expect(capturedColor, const Color(0xFFFF0000));
    },
  );

  testWidgets('ComponentStyleVariantScope channels are isolated per component theme type', (
    WidgetTester tester,
  ) async {
    StyleVariant? buttonVariant;

    await tester.pumpWidget(
      _MockButtonTheme(
        data: const _MockButtonThemeData(variant: StyleVariant.cupertino27),
        child: _MockSwitchTheme(
          child: Builder(
            builder: (BuildContext context) {
              buttonVariant = _MockButtonTheme.variantOf(context);
              // _MockSwitchTheme has no variant and there is no global scope,
              // so this must throw rather than reading _MockButtonTheme's channel.
              _MockSwitchTheme.variantOf(context);
              return const SizedBox();
            },
          ),
        ),
      ),
    );

    expect(buttonVariant, StyleVariant.cupertino27);
    expect(tester.takeException(), isFlutterError);
  });

  testWidgets('Style-only component theme above StyleVariantScope does not throw prematurely', (
    WidgetTester tester,
  ) async {
    StyleVariant? resolvedVariant;
    Color? resolvedColor;

    await tester.pumpWidget(
      _MockButtonTheme(
        data: const _MockButtonThemeData(color: Color(0xFF00FF00)),
        child: StyleVariantScope(
          variant: StyleVariant.cupertino27,
          child: Builder(
            builder: (BuildContext context) {
              resolvedVariant = _MockButtonTheme.variantOf(context);
              resolvedColor = _MockButtonTheme.of(context).color;
              return const SizedBox();
            },
          ),
        ),
      ),
    );

    expect(resolvedVariant, StyleVariant.cupertino27);
    expect(resolvedColor, const Color(0xFF00FF00));
  });

  test('StyleVariantScope and ComponentStyleVariantScope implement debugFillProperties', () {
    final scopeBuilder = DiagnosticPropertiesBuilder();
    const StyleVariantScope(
      variant: StyleVariant.cupertino27,
      child: SizedBox(),
    ).debugFillProperties(scopeBuilder);
    expect(
      scopeBuilder.properties
          .where((DiagnosticsNode node) => !node.isFiltered(DiagnosticLevel.info))
          .map((DiagnosticsNode node) => node.toString())
          .toList(),
      <String>['variant: cupertino27'],
    );

    final componentBuilder = DiagnosticPropertiesBuilder();
    const ComponentStyleVariantScope<_MockButtonTheme>(
      variant: StyleVariant.cupertino27,
      child: SizedBox(),
    ).debugFillProperties(componentBuilder);
    expect(
      componentBuilder.properties
          .where((DiagnosticsNode node) => !node.isFiltered(DiagnosticLevel.info))
          .map((DiagnosticsNode node) => node.toString())
          .toList(),
      <String>['variant: cupertino27'],
    );
  });
}
