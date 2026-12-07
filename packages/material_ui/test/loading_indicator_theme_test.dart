// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('LoadingIndicatorThemeData copyWith, ==, hashCode', () {
    expect(const LoadingIndicatorThemeData(), const LoadingIndicatorThemeData().copyWith());
    expect(
      const LoadingIndicatorThemeData().hashCode,
      const LoadingIndicatorThemeData().copyWith().hashCode,
    );

    const data = LoadingIndicatorThemeData(
      color: Color(0xFFFFFFF0),
      containerColor: Color(0xFFFFFFF1),
      containerShape: CircleBorder(),
      constraints: BoxConstraints.tightFor(width: 24, height: 24),
    );
    expect(data.copyWith(), data);
    expect(data.copyWith().hashCode, data.hashCode);

    const otherData = LoadingIndicatorThemeData(
      color: Color(0xFFFFFFF2),
      containerColor: Color(0xFFFFFFF3),
      containerShape: StadiumBorder(),
      constraints: BoxConstraints.tightFor(width: 32, height: 32),
    );
    expect(
      data.copyWith(
        color: otherData.color,
        containerColor: otherData.containerColor,
        containerShape: otherData.containerShape,
        constraints: otherData.constraints,
      ),
      otherData,
    );
    expect(data, isNot(data.copyWith(color: otherData.color)));
    expect(data, isNot(data.copyWith(containerColor: otherData.containerColor)));
    expect(data, isNot(data.copyWith(containerShape: otherData.containerShape)));
    expect(data, isNot(data.copyWith(constraints: otherData.constraints)));
  });

  test('LoadingIndicatorThemeData lerp special cases', () {
    expect(LoadingIndicatorThemeData.lerp(null, null, 0), null);
    const data = LoadingIndicatorThemeData();
    expect(identical(LoadingIndicatorThemeData.lerp(data, data, 0.5), data), true);
  });

  test('LoadingIndicatorThemeData lerp', () {
    const a = LoadingIndicatorThemeData(
      color: Color(0xFF000000),
      containerColor: Color(0xFF000000),
      containerShape: RoundedRectangleBorder(),
      constraints: BoxConstraints.tightFor(width: 20, height: 20),
    );
    const b = LoadingIndicatorThemeData(
      color: Color(0xFFFFFFFF),
      containerColor: Color(0xFFFFFFFF),
      containerShape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
      constraints: BoxConstraints.tightFor(width: 40, height: 40),
    );

    final LoadingIndicatorThemeData lerped = LoadingIndicatorThemeData.lerp(a, b, 0.5)!;
    expect(lerped.color, isSameColorAs(const Color(0xFF7F7F7F)));
    expect(lerped.containerColor, isSameColorAs(const Color(0xFF7F7F7F)));
    expect(
      lerped.containerShape,
      const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(5))),
    );
    expect(lerped.constraints, const BoxConstraints.tightFor(width: 30, height: 30));
  });

  test('LoadingIndicatorThemeData defaults', () {
    const themeData = LoadingIndicatorThemeData();
    expect(themeData.color, null);
    expect(themeData.containerColor, null);
    expect(themeData.containerShape, null);
    expect(themeData.constraints, null);

    expect(ThemeData().loadingIndicatorTheme, themeData);
  });

  testWidgets('Default LoadingIndicatorThemeData debugFillProperties', (WidgetTester tester) async {
    final builder = DiagnosticPropertiesBuilder();
    const LoadingIndicatorThemeData().debugFillProperties(builder);

    final List<String> description = builder.properties
        .where((DiagnosticsNode node) => !node.isFiltered(DiagnosticLevel.info))
        .map((DiagnosticsNode node) => node.toString())
        .toList();

    expect(description, <String>[]);
  });

  testWidgets('LoadingIndicatorThemeData implements debugFillProperties', (
    WidgetTester tester,
  ) async {
    final builder = DiagnosticPropertiesBuilder();
    const LoadingIndicatorThemeData(
      color: Color(0xFFFFFFF0),
      containerColor: Color(0xFFFFFFF1),
      containerShape: CircleBorder(),
      constraints: BoxConstraints.tightFor(width: 24, height: 24),
    ).debugFillProperties(builder);

    final List<String> description = builder.properties
        .where((DiagnosticsNode node) => !node.isFiltered(DiagnosticLevel.info))
        .map((DiagnosticsNode node) => node.toString())
        .toList();

    expect(description, <String>[
      'color: ${const Color(0xFFFFFFF0)}',
      'containerColor: ${const Color(0xFFFFFFF1)}',
      'containerShape: CircleBorder(BorderSide(width: 0.0, style: none))',
      'constraints: BoxConstraints(w=24.0, h=24.0)',
    ]);
  });

  testWidgets('LoadingIndicatorTheme.of falls back to ThemeData.loadingIndicatorTheme', (
    WidgetTester tester,
  ) async {
    const themeData = LoadingIndicatorThemeData(color: Color(0xFFFFFFF0));
    const localThemeData = LoadingIndicatorThemeData(color: Color(0xFFFFFFF1));

    late LoadingIndicatorThemeData globalTheme;
    late LoadingIndicatorThemeData localTheme;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(loadingIndicatorTheme: themeData),
        home: Column(
          children: <Widget>[
            Builder(
              builder: (BuildContext context) {
                globalTheme = LoadingIndicatorTheme.of(context);
                return const SizedBox();
              },
            ),
            LoadingIndicatorTheme(
              data: localThemeData,
              child: Builder(
                builder: (BuildContext context) {
                  localTheme = LoadingIndicatorTheme.of(context);
                  return const SizedBox();
                },
              ),
            ),
          ],
        ),
      ),
    );

    expect(globalTheme, themeData);
    expect(localTheme, localThemeData);
  });

  testWidgets('LoadingIndicatorTheme.wrap', (WidgetTester tester) async {
    const color = Color(0xFFFFFFF0);
    const Widget indicator = Center(child: LoadingIndicator(value: 0.5));
    late BuildContext themedContext;

    await tester.pumpWidget(
      MaterialApp(
        home: LoadingIndicatorTheme(
          data: const LoadingIndicatorThemeData(color: color),
          child: Builder(
            builder: (BuildContext context) {
              themedContext = context;
              return const SizedBox();
            },
          ),
        ),
      ),
    );

    // A route is built under the Navigator, outside of the LoadingIndicatorTheme,
    // unless the theme is captured.
    Navigator.of(themedContext).push<void>(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => InheritedTheme.captureAll(themedContext, indicator),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(LoadingIndicator), paints..path(color: color));

    Navigator.of(themedContext).pop();
    await tester.pumpAndSettle();

    Navigator.of(themedContext)
        .push<void>(MaterialPageRoute<void>(builder: (BuildContext context) => indicator));
    await tester.pumpAndSettle();
    expect(find.byType(LoadingIndicator), paints..path(color: ThemeData().colorScheme.primary));
  });

  testWidgets('LoadingIndicator repaints when the LoadingIndicatorTheme changes', (
    WidgetTester tester,
  ) async {
    const color = Color(0xFFFFFFF0);
    const otherColor = Color(0xFFFFFFF1);

    Widget buildFrame(Color color) {
      return MaterialApp(
        home: Center(
          child: LoadingIndicatorTheme(
            data: LoadingIndicatorThemeData(color: color),
            // The indicator is const, so it is only rebuilt when the theme
            // notifies it of the change.
            child: const LoadingIndicator(value: 0.5),
          ),
        ),
      );
    }

    CustomPainter painterOf() {
      return tester
          .widget<CustomPaint>(
            find.descendant(of: find.byType(LoadingIndicator), matching: find.byType(CustomPaint)),
          )
          .painter!;
    }

    await tester.pumpWidget(buildFrame(color));
    final CustomPainter painter = painterOf();
    expect(find.byType(LoadingIndicator), paints..path(color: color));

    await tester.pumpWidget(buildFrame(otherColor));
    expect(painterOf().shouldRepaint(painter), isTrue);
    expect(find.byType(LoadingIndicator), paints..path(color: otherColor));
  });

  testWidgets('LoadingIndicatorTheme overrides the default colors and shape', (
    WidgetTester tester,
  ) async {
    const color = Color(0xFFFFFFF0);
    const containerColor = Color(0xFFFFFFF1);
    const containerShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(8)),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          loadingIndicatorTheme: const LoadingIndicatorThemeData(
            color: color,
            containerColor: containerColor,
            containerShape: containerShape,
          ),
        ),
        home: const Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              LoadingIndicator(value: 0.5),
              LoadingIndicator.contained(value: 0.5),
            ],
          ),
        ),
      ),
    );

    final decoration =
        tester.widget<DecoratedBox>(find.byType(DecoratedBox)).decoration as ShapeDecoration;
    expect(decoration.color, containerColor);
    expect(decoration.shape, containerShape);
    expect(find.byType(LoadingIndicator).first, paints..path(color: color));
    expect(find.byType(LoadingIndicator).last, paints..path(color: color));
  });

  testWidgets('LoadingIndicatorTheme overrides the default constraints', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          loadingIndicatorTheme: const LoadingIndicatorThemeData(
            constraints: BoxConstraints.tightFor(width: 24, height: 24),
          ),
        ),
        home: const Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              LoadingIndicator(),
              LoadingIndicator.contained(),
              LoadingIndicator(constraints: BoxConstraints.tightFor(width: 32, height: 32)),
            ],
          ),
        ),
      ),
    );

    expect(tester.getSize(find.byType(LoadingIndicator).at(0)), const Size.square(24));
    expect(tester.getSize(find.byType(LoadingIndicator).at(1)), const Size.square(24));
    expect(tester.getSize(find.byType(LoadingIndicator).at(2)), const Size.square(32));
  });

  testWidgets('Local LoadingIndicatorTheme takes precedence over ThemeData', (
    WidgetTester tester,
  ) async {
    const globalColor = Color(0xFFFFFFF0);
    const localColor = Color(0xFFFFFFF1);

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          loadingIndicatorTheme: const LoadingIndicatorThemeData(color: globalColor),
        ),
        home: const Center(
          child: LoadingIndicatorTheme(
            data: LoadingIndicatorThemeData(color: localColor),
            child: LoadingIndicator(value: 0.5),
          ),
        ),
      ),
    );

    expect(find.byType(LoadingIndicator), paints..path(color: localColor));
  });

  testWidgets('LoadingIndicator properties take precedence over the theme', (
    WidgetTester tester,
  ) async {
    const color = Color(0xFFFFFFF2);
    const containerColor = Color(0xFFFFFFF3);
    const containerShape = CircleBorder();

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          loadingIndicatorTheme: const LoadingIndicatorThemeData(
            color: Color(0xFFFFFFF0),
            containerColor: Color(0xFFFFFFF1),
            containerShape: RoundedRectangleBorder(),
          ),
        ),
        home: const Center(
          child: LoadingIndicator.contained(
            value: 0.5,
            color: color,
            containerColor: containerColor,
            containerShape: containerShape,
          ),
        ),
      ),
    );

    final decoration =
        tester.widget<DecoratedBox>(find.byType(DecoratedBox)).decoration as ShapeDecoration;
    expect(decoration.color, containerColor);
    expect(decoration.shape, containerShape);
    expect(find.byType(LoadingIndicator), paints..path(color: color));
  });
}
