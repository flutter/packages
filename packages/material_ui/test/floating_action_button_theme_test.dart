// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('FloatingActionButtonThemeData copyWith, ==, hashCode basics', () {
    expect(const FloatingActionButtonThemeData(), const FloatingActionButtonThemeData().copyWith());
    expect(
      const FloatingActionButtonThemeData().hashCode,
      const FloatingActionButtonThemeData().copyWith().hashCode,
    );
  });

  test('FloatingActionButtonThemeData lerp special cases', () {
    expect(FloatingActionButtonThemeData.lerp(null, null, 0), null);
    const data = FloatingActionButtonThemeData();
    expect(identical(FloatingActionButtonThemeData.lerp(data, data, 0.5), data), true);
  });

  test('FloatingActionButtonThemeData copyWith, ==, hashCode, and lerp for variant', () {
    const data = FloatingActionButtonThemeData(variant: StyleVariant.material3Expressive);
    expect(
      const FloatingActionButtonThemeData().copyWith(variant: StyleVariant.material3Expressive),
      data,
    );
    expect(
      const FloatingActionButtonThemeData()
          .copyWith(variant: StyleVariant.material3Expressive)
          .hashCode,
      data.hashCode,
    );
    expect(data, isNot(data.copyWith(variant: StyleVariant.material3)));

    const other = FloatingActionButtonThemeData(variant: StyleVariant.material3);
    expect(
      FloatingActionButtonThemeData.lerp(data, other, 0.25)!.variant,
      StyleVariant.material3Expressive,
    );
    expect(FloatingActionButtonThemeData.lerp(data, other, 0.75)!.variant, StyleVariant.material3);
  });

  test(
    'FloatingActionButtonThemeData copyWith, ==, hashCode, and lerp for mediumSizeConstraints',
    () {
      const constraints = BoxConstraints.tightFor(width: 100.0, height: 100.0);
      const data = FloatingActionButtonThemeData(mediumSizeConstraints: constraints);
      expect(
        const FloatingActionButtonThemeData().copyWith(mediumSizeConstraints: constraints),
        data,
      );
      expect(
        const FloatingActionButtonThemeData().copyWith(mediumSizeConstraints: constraints).hashCode,
        data.hashCode,
      );
      expect(
        data,
        isNot(data.copyWith(mediumSizeConstraints: const BoxConstraints.tightFor(width: 1.0))),
      );
      expect(
        FloatingActionButtonThemeData.lerp(
          data,
          const FloatingActionButtonThemeData(
            mediumSizeConstraints: BoxConstraints.tightFor(width: 200.0, height: 200.0),
          ),
          0.25,
        )!.mediumSizeConstraints,
        const BoxConstraints.tightFor(width: 125.0, height: 125.0),
      );
    },
  );

  test(
    'FloatingActionButtonThemeData copyWith, ==, hashCode, and lerp for extendedSizeVariant',
    () {
      const data = FloatingActionButtonThemeData(
        extendedSizeVariant: FloatingActionButtonSizeVariant.large,
      );
      expect(
        const FloatingActionButtonThemeData().copyWith(
          extendedSizeVariant: FloatingActionButtonSizeVariant.large,
        ),
        data,
      );
      expect(
        const FloatingActionButtonThemeData()
            .copyWith(extendedSizeVariant: FloatingActionButtonSizeVariant.large)
            .hashCode,
        data.hashCode,
      );
      expect(
        data,
        isNot(data.copyWith(extendedSizeVariant: FloatingActionButtonSizeVariant.medium)),
      );

      const other = FloatingActionButtonThemeData(
        extendedSizeVariant: FloatingActionButtonSizeVariant.medium,
      );
      expect(
        FloatingActionButtonThemeData.lerp(data, other, 0.25)!.extendedSizeVariant,
        FloatingActionButtonSizeVariant.large,
      );
      expect(
        FloatingActionButtonThemeData.lerp(data, other, 0.75)!.extendedSizeVariant,
        FloatingActionButtonSizeVariant.medium,
      );
    },
  );

  group('FloatingActionButtonTheme.variantOf', () {
    Future<StyleVariant> pumpAndGetVariant(
      WidgetTester tester,
      Widget Function(Widget) wrap,
    ) async {
      late StyleVariant variant;
      await tester.pumpWidget(
        wrap(
          Builder(
            builder: (BuildContext context) {
              variant = FloatingActionButtonTheme.variantOf(context);
              return const SizedBox();
            },
          ),
        ),
      );
      return variant;
    }

    testWidgets('defaults to material3', (WidgetTester tester) async {
      expect(
        await pumpAndGetVariant(tester, (Widget child) => MaterialApp(home: child)),
        StyleVariant.material3,
      );
    });

    testWidgets('uses ThemeData.floatingActionButtonTheme', (WidgetTester tester) async {
      expect(
        await pumpAndGetVariant(
          tester,
          (Widget child) => MaterialApp(
            theme: ThemeData(
              floatingActionButtonTheme: const FloatingActionButtonThemeData(
                variant: StyleVariant.material3Expressive,
              ),
            ),
            home: child,
          ),
        ),
        StyleVariant.material3Expressive,
      );
    });

    testWidgets('inherits from an ancestor FloatingActionButtonTheme', (WidgetTester tester) async {
      expect(
        await pumpAndGetVariant(
          tester,
          (Widget child) => MaterialApp(
            home: FloatingActionButtonTheme(
              data: const FloatingActionButtonThemeData(variant: StyleVariant.material3Expressive),
              child: FloatingActionButtonTheme(
                data: const FloatingActionButtonThemeData(backgroundColor: Color(0xFF00FF00)),
                child: child,
              ),
            ),
          ),
        ),
        StyleVariant.material3Expressive,
      );
    });

    testWidgets('a nested FloatingActionButtonTheme can opt back out', (WidgetTester tester) async {
      expect(
        await pumpAndGetVariant(
          tester,
          (Widget child) => MaterialApp(
            theme: ThemeData(
              floatingActionButtonTheme: const FloatingActionButtonThemeData(
                variant: StyleVariant.material3Expressive,
              ),
            ),
            home: FloatingActionButtonTheme(
              data: const FloatingActionButtonThemeData(variant: StyleVariant.material3),
              child: child,
            ),
          ),
        ),
        StyleVariant.material3,
      );
    });

    testWidgets('an enclosing FloatingActionButtonTheme takes precedence over a closer Theme', (
      WidgetTester tester,
    ) async {
      expect(
        await pumpAndGetVariant(
          tester,
          (Widget child) => MaterialApp(
            home: FloatingActionButtonTheme(
              data: const FloatingActionButtonThemeData(variant: StyleVariant.material3),
              child: Theme(
                data: ThemeData(
                  floatingActionButtonTheme: const FloatingActionButtonThemeData(
                    variant: StyleVariant.material3Expressive,
                  ),
                ),
                child: child,
              ),
            ),
          ),
        ),
        StyleVariant.material3,
      );
    });
  });

  testWidgets(
    'Material3: Default values are used when no FloatingActionButton or FloatingActionButtonThemeData properties are specified',
    (WidgetTester tester) async {
      const colorScheme = ColorScheme.light();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.from(colorScheme: colorScheme),
          home: Scaffold(
            floatingActionButton: FloatingActionButton(
              onPressed: () {},
              child: const Icon(Icons.add),
            ),
          ),
        ),
      );

      expect(_getRawMaterialButton(tester).fillColor, colorScheme.primaryContainer);
      expect(_getRichText(tester).text.style!.color, colorScheme.onPrimaryContainer);

      // These defaults come directly from the [FloatingActionButton].
      expect(_getRawMaterialButton(tester).elevation, 6);
      expect(_getRawMaterialButton(tester).highlightElevation, 6);
      expect(
        _getRawMaterialButton(tester).shape,
        const RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16.0))),
      );
      expect(
        _getRawMaterialButton(tester).splashColor,
        colorScheme.onPrimaryContainer.withOpacity(0.1),
      );
      expect(
        _getRawMaterialButton(tester).constraints,
        const BoxConstraints.tightFor(width: 56.0, height: 56.0),
      );
      expect(_getIconSize(tester).width, 24.0);
      expect(_getIconSize(tester).height, 24.0);
    },
  );

  testWidgets(
    'Material2: Default values are used when no FloatingActionButton or FloatingActionButtonThemeData properties are specified',
    (WidgetTester tester) async {
      const colorScheme = ColorScheme.light();
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.from(useMaterial3: false, colorScheme: colorScheme),
          home: Scaffold(
            floatingActionButton: FloatingActionButton(
              onPressed: () {},
              child: const Icon(Icons.add),
            ),
          ),
        ),
      );

      expect(_getRawMaterialButton(tester).fillColor, colorScheme.secondary);
      expect(_getRichText(tester).text.style!.color, colorScheme.onSecondary);

      // These defaults come directly from the [FloatingActionButton].
      expect(_getRawMaterialButton(tester).elevation, 6);
      expect(_getRawMaterialButton(tester).highlightElevation, 12);
      expect(_getRawMaterialButton(tester).shape, const CircleBorder());
      expect(_getRawMaterialButton(tester).splashColor, ThemeData().splashColor);
      expect(
        _getRawMaterialButton(tester).constraints,
        const BoxConstraints.tightFor(width: 56.0, height: 56.0),
      );
      expect(_getIconSize(tester).width, 24.0);
      expect(_getIconSize(tester).height, 24.0);
    },
  );

  testWidgets(
    'FloatingActionButtonThemeData values are used when no FloatingActionButton properties are specified',
    (WidgetTester tester) async {
      const backgroundColor = Color(0xBEEFBEEF);
      const foregroundColor = Color(0xFACEFACE);
      const splashColor = Color(0xCAFEFEED);
      const double elevation = 7;
      const double disabledElevation = 1;
      const double highlightElevation = 13;
      const ShapeBorder shape = StadiumBorder();
      const constraints = BoxConstraints.tightFor(width: 100.0, height: 100.0);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            floatingActionButtonTheme: const FloatingActionButtonThemeData(
              backgroundColor: backgroundColor,
              foregroundColor: foregroundColor,
              splashColor: splashColor,
              elevation: elevation,
              disabledElevation: disabledElevation,
              highlightElevation: highlightElevation,
              shape: shape,
              sizeConstraints: constraints,
            ),
          ),
          home: Scaffold(
            floatingActionButton: FloatingActionButton(
              onPressed: () {},
              child: const Icon(Icons.add),
            ),
          ),
        ),
      );

      expect(_getRawMaterialButton(tester).fillColor, backgroundColor);
      expect(_getRichText(tester).text.style!.color, foregroundColor);
      expect(_getRawMaterialButton(tester).elevation, elevation);
      expect(_getRawMaterialButton(tester).disabledElevation, disabledElevation);
      expect(_getRawMaterialButton(tester).highlightElevation, highlightElevation);
      expect(_getRawMaterialButton(tester).shape, shape);
      expect(_getRawMaterialButton(tester).splashColor, splashColor);
      expect(_getRawMaterialButton(tester).constraints, constraints);
    },
  );

  testWidgets(
    'FloatingActionButton values take priority over FloatingActionButtonThemeData values when both properties are specified',
    (WidgetTester tester) async {
      const backgroundColor = Color(0x00000001);
      const foregroundColor = Color(0x00000002);
      const splashColor = Color(0x00000003);
      const double elevation = 7;
      const double disabledElevation = 1;
      const double highlightElevation = 13;
      const ShapeBorder shape = StadiumBorder();

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            floatingActionButtonTheme: const FloatingActionButtonThemeData(
              backgroundColor: Color(0x00000004),
              foregroundColor: Color(0x00000005),
              splashColor: Color(0x00000006),
              elevation: 23,
              disabledElevation: 11,
              highlightElevation: 43,
              shape: BeveledRectangleBorder(),
            ),
          ),
          home: Scaffold(
            floatingActionButton: FloatingActionButton(
              onPressed: () {},
              backgroundColor: backgroundColor,
              foregroundColor: foregroundColor,
              splashColor: splashColor,
              elevation: elevation,
              disabledElevation: disabledElevation,
              highlightElevation: highlightElevation,
              shape: shape,
              child: const Icon(Icons.add),
            ),
          ),
        ),
      );

      expect(_getRawMaterialButton(tester).fillColor, backgroundColor);
      expect(_getRichText(tester).text.style!.color, foregroundColor);
      expect(_getRawMaterialButton(tester).elevation, elevation);
      expect(_getRawMaterialButton(tester).disabledElevation, disabledElevation);
      expect(_getRawMaterialButton(tester).highlightElevation, highlightElevation);
      expect(_getRawMaterialButton(tester).shape, shape);
      expect(_getRawMaterialButton(tester).splashColor, splashColor);
    },
  );

  testWidgets('Local FloatingActionButtonTheme properties are used', (WidgetTester tester) async {
    const backgroundColor = Color(0x00000001);
    const foregroundColor = Color(0x00000002);
    const splashColor = Color(0x00000003);
    const double elevation = 7;
    const double disabledElevation = 1;
    const double highlightElevation = 13;
    const ShapeBorder shape = StadiumBorder();

    await tester.pumpWidget(
      MaterialApp(
        home: FloatingActionButtonTheme(
          data: const FloatingActionButtonThemeData(
            backgroundColor: backgroundColor,
            foregroundColor: foregroundColor,
            splashColor: splashColor,
            elevation: elevation,
            disabledElevation: disabledElevation,
            highlightElevation: highlightElevation,
            shape: shape,
          ),
          child: Scaffold(
            floatingActionButton: FloatingActionButton(
              onPressed: () {},
              child: const Icon(Icons.add),
            ),
          ),
        ),
      ),
    );

    expect(_getRawMaterialButton(tester).fillColor, backgroundColor);
    expect(_getRichText(tester).text.style!.color, foregroundColor);
    expect(_getRawMaterialButton(tester).elevation, elevation);
    expect(_getRawMaterialButton(tester).disabledElevation, disabledElevation);
    expect(_getRawMaterialButton(tester).highlightElevation, highlightElevation);
    expect(_getRawMaterialButton(tester).shape, shape);
    expect(_getRawMaterialButton(tester).splashColor, splashColor);
  });

  testWidgets(
    'Local FloatingActionButtonTheme takes priority over ThemeData.floatingActionButtonTheme',
    (WidgetTester tester) async {
      const backgroundColor = Color(0x00000001);
      const foregroundColor = Color(0x00000002);
      const splashColor = Color(0x00000003);
      const double elevation = 7;
      const double disabledElevation = 1;
      const double highlightElevation = 13;
      const ShapeBorder shape = StadiumBorder();

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            floatingActionButtonTheme: const FloatingActionButtonThemeData(
              backgroundColor: Color(0x00000004),
              foregroundColor: Color(0x00000005),
              splashColor: Color(0x00000006),
              elevation: 23,
              disabledElevation: 11,
              highlightElevation: 43,
              shape: BeveledRectangleBorder(),
            ),
          ),
          home: FloatingActionButtonTheme(
            data: const FloatingActionButtonThemeData(
              backgroundColor: backgroundColor,
              foregroundColor: foregroundColor,
              splashColor: splashColor,
              elevation: elevation,
              disabledElevation: disabledElevation,
              highlightElevation: highlightElevation,
              shape: shape,
            ),
            child: Scaffold(
              floatingActionButton: FloatingActionButton(
                onPressed: () {},
                child: const Icon(Icons.add),
              ),
            ),
          ),
        ),
      );

      expect(_getRawMaterialButton(tester).fillColor, backgroundColor);
      expect(_getRichText(tester).text.style!.color, foregroundColor);
      expect(_getRawMaterialButton(tester).elevation, elevation);
      expect(_getRawMaterialButton(tester).disabledElevation, disabledElevation);
      expect(_getRawMaterialButton(tester).highlightElevation, highlightElevation);
      expect(_getRawMaterialButton(tester).shape, shape);
      expect(_getRawMaterialButton(tester).splashColor, splashColor);
    },
  );

  testWidgets('FloatingActionButton uses a custom shape when specified in the theme', (
    WidgetTester tester,
  ) async {
    const ShapeBorder customShape = BeveledRectangleBorder();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          floatingActionButton: FloatingActionButton(onPressed: () {}, shape: customShape),
        ),
      ),
    );

    expect(_getRawMaterialButton(tester).shape, customShape);
  });

  testWidgets('FloatingActionButton.small uses custom constraints when specified in the theme', (
    WidgetTester tester,
  ) async {
    const constraints = BoxConstraints.tightFor(width: 100.0, height: 100.0);
    const iconSize = 24.0;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          floatingActionButtonTheme: const FloatingActionButtonThemeData(
            smallSizeConstraints: constraints,
          ),
        ),
        home: Scaffold(
          floatingActionButton: FloatingActionButton.small(
            onPressed: () {},
            child: const Icon(Icons.add),
          ),
        ),
      ),
    );

    expect(_getRawMaterialButton(tester).constraints, constraints);
    expect(_getIconSize(tester).width, iconSize);
    expect(_getIconSize(tester).height, iconSize);
  });

  testWidgets('FloatingActionButton.large uses custom constraints when specified in the theme', (
    WidgetTester tester,
  ) async {
    const constraints = BoxConstraints.tightFor(width: 100.0, height: 100.0);
    const iconSize = 36.0;

    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(
          floatingActionButtonTheme: const FloatingActionButtonThemeData(
            largeSizeConstraints: constraints,
          ),
        ),
        home: Scaffold(
          floatingActionButton: FloatingActionButton.large(
            onPressed: () {},
            child: const Icon(Icons.add),
          ),
        ),
      ),
    );

    expect(_getRawMaterialButton(tester).constraints, constraints);
    expect(_getIconSize(tester).width, iconSize);
    expect(_getIconSize(tester).height, iconSize);
  });

  testWidgets(
    'Material3: FloatingActionButton.extended uses custom properties when specified in the theme',
    (WidgetTester tester) async {
      const colorScheme = ColorScheme.light();
      const iconKey = Key('icon');
      const labelKey = Key('label');
      const constraints = BoxConstraints.tightFor(height: 100.0);
      const iconLabelSpacing = 33.0;
      const padding = EdgeInsetsDirectional.only(start: 5.0, end: 6.0);
      const textStyle = TextStyle(letterSpacing: 2.0);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            colorScheme: colorScheme,
            floatingActionButtonTheme: const FloatingActionButtonThemeData(
              extendedSizeConstraints: constraints,
              extendedIconLabelSpacing: iconLabelSpacing,
              extendedPadding: padding,
              extendedTextStyle: textStyle,
            ),
          ),
          home: Scaffold(
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () {},
              label: const Text('Extended', key: labelKey),
              icon: const Icon(Icons.add, key: iconKey),
            ),
          ),
        ),
      );

      expect(_getRawMaterialButton(tester).constraints, constraints);
      expect(
        tester.getTopLeft(find.byKey(labelKey)).dx - tester.getTopRight(find.byKey(iconKey)).dx,
        iconLabelSpacing,
      );
      expect(
        tester.getTopLeft(find.byKey(iconKey)).dx -
            tester.getTopLeft(find.byType(FloatingActionButton)).dx,
        padding.start,
      );
      expect(
        tester.getTopRight(find.byType(FloatingActionButton)).dx -
            tester.getTopRight(find.byKey(labelKey)).dx,
        padding.end,
      );
      expect(
        _getRawMaterialButton(tester).textStyle,
        textStyle.copyWith(color: colorScheme.onPrimaryContainer),
      );
    },
  );

  testWidgets(
    'Material2: FloatingActionButton.extended uses custom properties when specified in the theme',
    (WidgetTester tester) async {
      const iconKey = Key('icon');
      const labelKey = Key('label');
      const constraints = BoxConstraints.tightFor(height: 100.0);
      const iconLabelSpacing = 33.0;
      const padding = EdgeInsetsDirectional.only(start: 5.0, end: 6.0);
      const textStyle = TextStyle(letterSpacing: 2.0);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            useMaterial3: false,
            floatingActionButtonTheme: const FloatingActionButtonThemeData(
              extendedSizeConstraints: constraints,
              extendedIconLabelSpacing: iconLabelSpacing,
              extendedPadding: padding,
              extendedTextStyle: textStyle,
            ),
          ),
          home: Scaffold(
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () {},
              label: const Text('Extended', key: labelKey),
              icon: const Icon(Icons.add, key: iconKey),
            ),
          ),
        ),
      );

      expect(_getRawMaterialButton(tester).constraints, constraints);
      expect(
        tester.getTopLeft(find.byKey(labelKey)).dx - tester.getTopRight(find.byKey(iconKey)).dx,
        iconLabelSpacing,
      );
      expect(
        tester.getTopLeft(find.byKey(iconKey)).dx -
            tester.getTopLeft(find.byType(FloatingActionButton)).dx,
        padding.start,
      );
      expect(
        tester.getTopRight(find.byType(FloatingActionButton)).dx -
            tester.getTopRight(find.byKey(labelKey)).dx,
        padding.end,
      );
      // The color comes from the default color scheme's onSecondary value.
      expect(
        _getRawMaterialButton(tester).textStyle,
        textStyle.copyWith(color: const Color(0xffffffff)),
      );
    },
  );

  testWidgets(
    'Material3: FloatingActionButton.extended custom properties takes priority over FloatingActionButtonThemeData spacing',
    (WidgetTester tester) async {
      const colorScheme = ColorScheme.light();
      const iconKey = Key('icon');
      const labelKey = Key('label');
      const iconLabelSpacing = 33.0;
      const padding = EdgeInsetsDirectional.only(start: 5.0, end: 6.0);
      const textStyle = TextStyle(letterSpacing: 2.0);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            colorScheme: colorScheme,
            floatingActionButtonTheme: const FloatingActionButtonThemeData(
              extendedIconLabelSpacing: 25.0,
              extendedPadding: EdgeInsetsDirectional.only(start: 7.0, end: 8.0),
              extendedTextStyle: TextStyle(letterSpacing: 3.0),
            ),
          ),
          home: Scaffold(
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () {},
              label: const Text('Extended', key: labelKey),
              icon: const Icon(Icons.add, key: iconKey),
              extendedIconLabelSpacing: iconLabelSpacing,
              extendedPadding: padding,
              extendedTextStyle: textStyle,
            ),
          ),
        ),
      );

      expect(
        tester.getTopLeft(find.byKey(labelKey)).dx - tester.getTopRight(find.byKey(iconKey)).dx,
        iconLabelSpacing,
      );
      expect(
        tester.getTopLeft(find.byKey(iconKey)).dx -
            tester.getTopLeft(find.byType(FloatingActionButton)).dx,
        padding.start,
      );
      expect(
        tester.getTopRight(find.byType(FloatingActionButton)).dx -
            tester.getTopRight(find.byKey(labelKey)).dx,
        padding.end,
      );
      expect(
        _getRawMaterialButton(tester).textStyle,
        textStyle.copyWith(color: colorScheme.onPrimaryContainer),
      );
    },
  );

  testWidgets(
    'Material2: FloatingActionButton.extended custom properties takes priority over FloatingActionButtonThemeData spacing',
    (WidgetTester tester) async {
      const iconKey = Key('icon');
      const labelKey = Key('label');
      const iconLabelSpacing = 33.0;
      const padding = EdgeInsetsDirectional.only(start: 5.0, end: 6.0);
      const textStyle = TextStyle(letterSpacing: 2.0);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            useMaterial3: false,
            floatingActionButtonTheme: const FloatingActionButtonThemeData(
              extendedIconLabelSpacing: 25.0,
              extendedPadding: EdgeInsetsDirectional.only(start: 7.0, end: 8.0),
              extendedTextStyle: TextStyle(letterSpacing: 3.0),
            ),
          ),
          home: Scaffold(
            floatingActionButton: FloatingActionButton.extended(
              onPressed: () {},
              label: const Text('Extended', key: labelKey),
              icon: const Icon(Icons.add, key: iconKey),
              extendedIconLabelSpacing: iconLabelSpacing,
              extendedPadding: padding,
              extendedTextStyle: textStyle,
            ),
          ),
        ),
      );

      expect(
        tester.getTopLeft(find.byKey(labelKey)).dx - tester.getTopRight(find.byKey(iconKey)).dx,
        iconLabelSpacing,
      );
      expect(
        tester.getTopLeft(find.byKey(iconKey)).dx -
            tester.getTopLeft(find.byType(FloatingActionButton)).dx,
        padding.start,
      );
      expect(
        tester.getTopRight(find.byType(FloatingActionButton)).dx -
            tester.getTopRight(find.byKey(labelKey)).dx,
        padding.end,
      );
      // The color comes from the default color scheme's onSecondary value.
      expect(
        _getRawMaterialButton(tester).textStyle,
        textStyle.copyWith(color: const Color(0xffffffff)),
      );
    },
  );

  testWidgets('default FloatingActionButton debugFillProperties', (WidgetTester tester) async {
    final builder = DiagnosticPropertiesBuilder();
    const FloatingActionButtonThemeData().debugFillProperties(builder);

    final List<String> description = builder.properties
        .where((DiagnosticsNode node) => !node.isFiltered(DiagnosticLevel.info))
        .map((DiagnosticsNode node) => node.toString())
        .toList();

    expect(description, <String>[]);
  });

  testWidgets('Material implements debugFillProperties', (WidgetTester tester) async {
    final builder = DiagnosticPropertiesBuilder();
    const FloatingActionButtonThemeData(
      foregroundColor: Color(0xFEEDFEED),
      backgroundColor: Color(0xCAFECAFE),
      focusColor: Color(0xFEEDFEE1),
      hoverColor: Color(0xFEEDFEE2),
      splashColor: Color(0xFEEDFEE3),
      elevation: 23,
      focusElevation: 9,
      hoverElevation: 10,
      disabledElevation: 11,
      highlightElevation: 43,
      shape: BeveledRectangleBorder(),
      enableFeedback: true,
      iconSize: 42,
      sizeConstraints: BoxConstraints.tightFor(width: 100.0, height: 100.0),
      smallSizeConstraints: BoxConstraints.tightFor(width: 101.0, height: 101.0),
      mediumSizeConstraints: BoxConstraints.tightFor(width: 104.0, height: 104.0),
      largeSizeConstraints: BoxConstraints.tightFor(width: 102.0, height: 102.0),
      extendedSizeConstraints: BoxConstraints(minHeight: 103.0, maxHeight: 103.0),
      extendedIconLabelSpacing: 12,
      extendedPadding: EdgeInsetsDirectional.only(start: 7.0, end: 8.0),
      extendedTextStyle: TextStyle(letterSpacing: 2.0),
      extendedSizeVariant: FloatingActionButtonSizeVariant.medium,
      mouseCursor: WidgetStateMouseCursor.clickable,
      variant: StyleVariant.material3Expressive,
    ).debugFillProperties(builder);

    final List<String> description = builder.properties
        .where((DiagnosticsNode node) => !node.isFiltered(DiagnosticLevel.info))
        .map((DiagnosticsNode node) => node.toString())
        .toList();

    expect(description, <String>[
      'foregroundColor: ${const Color(0xfeedfeed)}',
      'backgroundColor: ${const Color(0xcafecafe)}',
      'focusColor: ${const Color(0xfeedfee1)}',
      'hoverColor: ${const Color(0xfeedfee2)}',
      'splashColor: ${const Color(0xfeedfee3)}',
      'elevation: 23.0',
      'focusElevation: 9.0',
      'hoverElevation: 10.0',
      'disabledElevation: 11.0',
      'highlightElevation: 43.0',
      'shape: BeveledRectangleBorder(BorderSide(width: 0.0, style: none), BorderRadius.zero)',
      'enableFeedback: true',
      'iconSize: 42.0',
      'sizeConstraints: BoxConstraints(w=100.0, h=100.0)',
      'smallSizeConstraints: BoxConstraints(w=101.0, h=101.0)',
      'mediumSizeConstraints: BoxConstraints(w=104.0, h=104.0)',
      'largeSizeConstraints: BoxConstraints(w=102.0, h=102.0)',
      'extendedSizeConstraints: BoxConstraints(0.0<=w<=Infinity, h=103.0)',
      'extendedIconLabelSpacing: 12.0',
      'extendedPadding: EdgeInsetsDirectional(7.0, 0.0, 8.0, 0.0)',
      'extendedTextStyle: TextStyle(inherit: true, letterSpacing: 2.0)',
      'extendedSizeVariant: medium',
      'mouseCursor: WidgetStateMouseCursor(clickable)',
      'variant: material3Expressive',
    ]);
  });

  testWidgets(
    'FloatingActionButton.mouseCursor uses FloatingActionButtonThemeData.mouseCursor when specified.',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            floatingActionButtonTheme: FloatingActionButtonThemeData(
              mouseCursor: WidgetStateProperty.all(SystemMouseCursors.text),
            ),
          ),
          home: Scaffold(
            floatingActionButton: FloatingActionButton(
              onPressed: () {},
              child: const Icon(Icons.add),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();
      final TestGesture gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer();
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(find.byType(FloatingActionButton)));
      await tester.pumpAndSettle();
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.text,
      );
    },
  );

  group('Material 3 Expressive', () {
    const m3eTheme = FloatingActionButtonThemeData(variant: StyleVariant.material3Expressive);

    testWidgets('FloatingActionButtonThemeData values are used when no FloatingActionButton '
        'properties are specified', (WidgetTester tester) async {
      const backgroundColor = Color(0xBEEFBEEF);
      const foregroundColor = Color(0xFACEFACE);
      const splashColor = Color(0xCAFEFEED);
      const double elevation = 7;
      const double highlightElevation = 13;
      const OutlinedBorder shape = StadiumBorder();
      const constraints = BoxConstraints.tightFor(width: 100.0, height: 100.0);

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            floatingActionButtonTheme: m3eTheme.copyWith(
              backgroundColor: backgroundColor,
              foregroundColor: foregroundColor,
              splashColor: splashColor,
              elevation: elevation,
              highlightElevation: highlightElevation,
              shape: shape,
              sizeConstraints: constraints,
              iconSize: 30.0,
            ),
          ),
          home: Scaffold(
            floatingActionButton: FloatingActionButton(
              onPressed: () {},
              child: const Icon(Icons.add),
            ),
          ),
        ),
      );

      expect(find.byType(RawMaterialButton), findsNothing);
      final Material material = _getMaterial(tester);
      expect(material.color, backgroundColor);
      expect(material.elevation, elevation);
      expect(material.shape, shape);
      expect(_getRichText(tester).text.style!.color, foregroundColor);
      expect(_getMaterialSize(tester), const Size(100.0, 100.0));
      expect(tester.getSize(find.byIcon(Icons.add)), const Size(30.0, 30.0));
      expect(
        _getInkWell(tester).overlayColor!.resolve(<WidgetState>{WidgetState.pressed}),
        splashColor,
      );
      // Unset state layer colors follow the theme's foreground color.
      expect(
        _getInkWell(tester).overlayColor!.resolve(<WidgetState>{WidgetState.hovered}),
        foregroundColor.withValues(alpha: 0.08),
      );

      final TestGesture gesture = await tester.startGesture(
        tester.getCenter(find.byType(FloatingActionButton)),
      );
      await tester.pump();
      expect(_getMaterial(tester).elevation, highlightElevation);
      await gesture.up();
    });

    testWidgets('FloatingActionButton values take priority over FloatingActionButtonThemeData '
        'values', (WidgetTester tester) async {
      const backgroundColor = Color(0x00000001);
      const foregroundColor = Color(0x00000002);
      const double elevation = 7;
      const OutlinedBorder shape = StadiumBorder();

      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            floatingActionButtonTheme: m3eTheme.copyWith(
              backgroundColor: const Color(0x00000004),
              foregroundColor: const Color(0x00000005),
              elevation: 23,
              shape: const BeveledRectangleBorder(),
            ),
          ),
          home: Scaffold(
            floatingActionButton: FloatingActionButton(
              onPressed: () {},
              backgroundColor: backgroundColor,
              foregroundColor: foregroundColor,
              elevation: elevation,
              shape: shape,
              child: const Icon(Icons.add),
            ),
          ),
        ),
      );

      final Material material = _getMaterial(tester);
      expect(material.color, backgroundColor);
      expect(material.elevation, elevation);
      expect(material.shape, shape);
      expect(_getRichText(tester).text.style!.color, foregroundColor);
      expect(
        _getInkWell(tester).overlayColor!.resolve(<WidgetState>{WidgetState.pressed}),
        foregroundColor.withValues(alpha: 0.1),
      );
    });

    testWidgets(
      'FloatingActionButtonThemeData state layer colors take priority over the state layer '
      'derived from FloatingActionButton.foregroundColor',
      (WidgetTester tester) async {
        const splashColor = Color(0x00000001);
        const hoverColor = Color(0x00000002);
        const focusColor = Color(0x00000003);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              floatingActionButtonTheme: m3eTheme.copyWith(
                splashColor: splashColor,
                hoverColor: hoverColor,
                focusColor: focusColor,
              ),
            ),
            home: Scaffold(
              floatingActionButton: FloatingActionButton(
                onPressed: () {},
                foregroundColor: const Color(0xFF00FF00),
                child: const Icon(Icons.add),
              ),
            ),
          ),
        );

        final WidgetStateProperty<Color?> overlayColor = _getInkWell(tester).overlayColor!;
        expect(overlayColor.resolve(<WidgetState>{WidgetState.pressed}), splashColor);
        expect(overlayColor.resolve(<WidgetState>{WidgetState.hovered}), hoverColor);
        expect(overlayColor.resolve(<WidgetState>{WidgetState.focused}), focusColor);
      },
    );

    testWidgets('Local FloatingActionButtonTheme opts in and its properties are used', (
      WidgetTester tester,
    ) async {
      const backgroundColor = Color(0x00000001);
      await tester.pumpWidget(
        MaterialApp(
          home: FloatingActionButtonTheme(
            data: m3eTheme.copyWith(backgroundColor: backgroundColor),
            child: Scaffold(
              floatingActionButton: FloatingActionButton(
                onPressed: () {},
                child: const Icon(Icons.add),
              ),
            ),
          ),
        ),
      );

      expect(find.byType(RawMaterialButton), findsNothing);
      expect(_getMaterial(tester).color, backgroundColor);
    });

    testWidgets('FloatingActionButton.medium uses mediumSizeConstraints from the theme', (
      WidgetTester tester,
    ) async {
      const constraints = BoxConstraints.tightFor(width: 100.0, height: 100.0);
      for (final theme in <ThemeData>[
        ThemeData(
          useMaterial3: false,
          floatingActionButtonTheme: const FloatingActionButtonThemeData(
            mediumSizeConstraints: constraints,
          ),
        ),
        ThemeData(
          floatingActionButtonTheme: const FloatingActionButtonThemeData(
            mediumSizeConstraints: constraints,
          ),
        ),
        ThemeData(floatingActionButtonTheme: m3eTheme.copyWith(mediumSizeConstraints: constraints)),
      ]) {
        await tester.pumpWidget(
          MaterialApp(
            theme: theme,
            home: Scaffold(
              floatingActionButton: FloatingActionButton.medium(
                onPressed: () {},
                child: const Icon(Icons.add),
              ),
            ),
          ),
        );

        expect(_getMaterialSize(tester), const Size(100.0, 100.0));
        expect(tester.getSize(find.byIcon(Icons.add)), const Size(28.0, 28.0));
      }
    });

    testWidgets(
      'FloatingActionButton.extended uses custom properties when specified in the theme',
      (WidgetTester tester) async {
        const colorScheme = ColorScheme.light();
        const iconKey = Key('icon');
        const labelKey = Key('label');
        const constraints = BoxConstraints.tightFor(height: 100.0);
        const iconLabelSpacing = 33.0;
        const padding = EdgeInsetsDirectional.only(start: 5.0, end: 6.0);
        const textStyle = TextStyle(letterSpacing: 2.0);

        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              colorScheme: colorScheme,
              floatingActionButtonTheme: m3eTheme.copyWith(
                extendedSizeConstraints: constraints,
                extendedIconLabelSpacing: iconLabelSpacing,
                extendedPadding: padding,
                extendedTextStyle: textStyle,
              ),
            ),
            home: Scaffold(
              floatingActionButton: FloatingActionButton.extended(
                onPressed: () {},
                label: const Text('Extended', key: labelKey),
                icon: const Icon(Icons.add, key: iconKey),
              ),
            ),
          ),
        );

        expect(_getMaterialSize(tester).height, 100.0);
        expect(
          tester.getTopLeft(find.byKey(labelKey)).dx - tester.getTopRight(find.byKey(iconKey)).dx,
          iconLabelSpacing,
        );
        final Rect materialRect = tester.getRect(_materialFinder());
        expect(tester.getTopLeft(find.byKey(iconKey)).dx - materialRect.left, padding.start);
        expect(materialRect.right - tester.getTopRight(find.byKey(labelKey)).dx, padding.end);
        expect(
          _getMaterial(tester).textStyle,
          textStyle.copyWith(color: colorScheme.onPrimaryContainer),
        );
      },
    );

    testWidgets(
      'FloatingActionButtonThemeData.iconSize applies to extended floating action buttons',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(floatingActionButtonTheme: m3eTheme.copyWith(iconSize: 40.0)),
            home: Scaffold(
              floatingActionButton: FloatingActionButton.extended(
                onPressed: () {},
                icon: const Icon(Icons.add),
                label: const Text('Extended'),
              ),
            ),
          ),
        );

        expect(tester.getSize(find.byIcon(Icons.add)), const Size(40.0, 40.0));
      },
    );

    testWidgets('A theme shape that is not an OutlinedBorder asserts', (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(floatingActionButtonTheme: m3eTheme.copyWith(shape: Border.all())),
          home: Scaffold(floatingActionButton: FloatingActionButton(onPressed: () {})),
        ),
      );

      expect(tester.takeException(), isAssertionError);
    });

    testWidgets('FloatingActionButton.mouseCursor uses FloatingActionButtonThemeData.mouseCursor', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData(
            floatingActionButtonTheme: m3eTheme.copyWith(
              mouseCursor: WidgetStateProperty.all(SystemMouseCursors.text),
            ),
          ),
          home: Scaffold(
            floatingActionButton: FloatingActionButton(
              onPressed: () {},
              child: const Icon(Icons.add),
            ),
          ),
        ),
      );

      final TestGesture gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer();
      addTearDown(gesture.removePointer);
      await gesture.moveTo(tester.getCenter(find.byType(FloatingActionButton)));
      await tester.pumpAndSettle();
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.text,
      );
    });
  });
}

RawMaterialButton _getRawMaterialButton(WidgetTester tester) {
  return tester.widget<RawMaterialButton>(
    find.descendant(
      of: find.byType(FloatingActionButton),
      matching: find.byType(RawMaterialButton),
    ),
  );
}

RichText _getRichText(WidgetTester tester) {
  return tester.widget<RichText>(
    find.descendant(of: find.byType(FloatingActionButton), matching: find.byType(RichText)),
  );
}

SizedBox _getIconSize(WidgetTester tester) {
  return tester.widget<SizedBox>(
    find.descendant(
      of: find.descendant(of: find.byType(FloatingActionButton), matching: find.byType(Icon)),
      matching: find.byType(SizedBox),
    ),
  );
}

Finder _materialFinder() {
  return find.descendant(of: find.byType(FloatingActionButton), matching: find.byType(Material));
}

Material _getMaterial(WidgetTester tester) {
  return tester.widget<Material>(_materialFinder());
}

Size _getMaterialSize(WidgetTester tester) {
  return tester.getSize(_materialFinder());
}

InkWell _getInkWell(WidgetTester tester) {
  return tester.widget<InkWell>(
    find.descendant(of: find.byType(FloatingActionButton), matching: find.byType(InkWell)),
  );
}
