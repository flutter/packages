// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:math' as math;
import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/rendering.dart' show RenderClipRRect, RenderParagraph, RendererBinding;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'dropdown_button_tester.dart';

const List<String> menuItems = <String>['one', 'two', 'three', 'four'];
void onChanged<T>(T _) {}
Finder _iconRichText(Key iconKey) {
  return find.descendant(of: find.byKey(iconKey), matching: find.byType(RichText));
}

Future<void> checkDropdownFormFieldColor(WidgetTester tester, {Color? color}) async {
  const text = 'foo';
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(useMaterial3: false),
      home: Material(
        child: Form(
          child: DropdownButtonFormField<String>(
            dropdownColor: color,
            initialValue: text,
            items: const <DropdownMenuItem<String>>[
              DropdownMenuItem<String>(value: text, child: Text(text)),
            ],
            onChanged: onChanged,
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text(text));
  await tester.pump();

  expect(
    find.ancestor(of: find.text(text).last, matching: find.byType(CustomPaint)).at(2),
    paints
      ..save()
      ..rrect()
      ..rrect()
      ..rrect()
      ..rrect(color: color ?? Colors.grey[50], hasMaskFilter: false),
  );
}

Finder findInputDecoratorBorderPainter() {
  return find.descendant(
    of: find.byWidgetPredicate((Widget w) => '${w.runtimeType}' == '_BorderContainer'),
    matching: find.byWidgetPredicate((Widget w) => w is CustomPaint),
  );
}

void verifyPaintedShadow(Finder customPaint, int elevation) {
  const originalRectangle = Rect.fromLTRB(0.0, 0.0, 800, 208.0);

  final boxShadows = List<BoxShadow>.generate(
    3,
    (int index) => kElevationToShadow[elevation]![index],
  );
  final rrects = List<RRect>.generate(3, (int index) {
    return RRect.fromRectAndRadius(
      originalRectangle.shift(boxShadows[index].offset).inflate(boxShadows[index].spreadRadius),
      const Radius.circular(2.0),
    );
  });

  expect(
    customPaint,
    paints
      ..save()
      ..rrect(rrect: rrects[0], color: boxShadows[0].color, hasMaskFilter: true)
      ..rrect(rrect: rrects[1], color: boxShadows[1].color, hasMaskFilter: true)
      ..rrect(rrect: rrects[2], color: boxShadows[2].color, hasMaskFilter: true),
  );
}

void main() {
  // Regression test for https://github.com/flutter/flutter/issues/87102
  testWidgets('label position test - show hint', (WidgetTester tester) async {
    int? value;

    await tester.pumpWidget(
      TestApp(
        textDirection: TextDirection.ltr,
        child: Material(
          child: DropdownButtonFormField<int?>(
            decoration: const InputDecoration(labelText: 'labelText'),
            initialValue: value,
            hint: const Text('Hint'),
            onChanged: (int? newValue) {
              value = newValue;
            },
            items: const <DropdownMenuItem<int?>>[
              DropdownMenuItem<int?>(value: 1, child: Text('One')),
              DropdownMenuItem<int?>(value: 2, child: Text('Two')),
              DropdownMenuItem<int?>(value: 3, child: Text('Three')),
            ],
          ),
        ),
      ),
    );

    expect(value, null);
    final Offset hintEmptyLabel = tester.getTopLeft(find.text('labelText'));

    // Select a item.
    await tester.tap(find.text('Hint'), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.tap(find.text('One').last);
    await tester.pumpAndSettle();

    expect(value, 1);
    final Offset oneValueLabel = tester.getTopLeft(find.text('labelText'));

    // The position of the label does not change.
    expect(hintEmptyLabel, oneValueLabel);
  });

  testWidgets('label position test - show disabledHint: disable', (WidgetTester tester) async {
    int? value;

    await tester.pumpWidget(
      TestApp(
        textDirection: TextDirection.ltr,
        child: Material(
          child: DropdownButtonFormField<int?>(
            decoration: const InputDecoration(labelText: 'labelText'),
            initialValue: value,
            // onChanged is null by default, which disables the menu and shows the disabledHint.
            disabledHint: const Text('disabledHint'),
            items: const <DropdownMenuItem<int?>>[
              DropdownMenuItem<int?>(value: 1, child: Text('One')),
              DropdownMenuItem<int?>(value: 2, child: Text('Two')),
              DropdownMenuItem<int?>(value: 3, child: Text('Three')),
            ],
          ),
        ),
      ),
    );

    expect(value, null); // disabledHint shown.
    final Offset hintEmptyLabel = tester.getTopLeft(find.text('labelText'));
    expect(hintEmptyLabel, const Offset(0.0, 8.0));
  });

  testWidgets('label position test - show disabledHint: enable + null item', (
    WidgetTester tester,
  ) async {
    int? value;

    await tester.pumpWidget(
      TestApp(
        textDirection: TextDirection.ltr,
        child: Material(
          child: DropdownButtonFormField<int?>(
            decoration: const InputDecoration(labelText: 'labelText'),
            initialValue: value,
            disabledHint: const Text('disabledHint'),
            onChanged: onChanged,
            items: null,
          ),
        ),
      ),
    );

    expect(value, null); // disabledHint shown.
    final Offset hintEmptyLabel = tester.getTopLeft(find.text('labelText'));
    expect(hintEmptyLabel, const Offset(0.0, 8.0));
  });

  testWidgets('label position test - show disabledHint: enable + empty item', (
    WidgetTester tester,
  ) async {
    int? value;

    await tester.pumpWidget(
      TestApp(
        textDirection: TextDirection.ltr,
        child: Material(
          child: DropdownButtonFormField<int?>(
            decoration: const InputDecoration(labelText: 'labelText'),
            initialValue: value,
            disabledHint: const Text('disabledHint'),
            onChanged: onChanged,
            items: const <DropdownMenuItem<int?>>[],
          ),
        ),
      ),
    );

    expect(value, null); // disabledHint shown.
    final Offset hintEmptyLabel = tester.getTopLeft(find.text('labelText'));
    expect(hintEmptyLabel, const Offset(0.0, 8.0));
  });

  testWidgets('label position test - show hint: enable + empty item', (WidgetTester tester) async {
    int? value;

    await tester.pumpWidget(
      TestApp(
        textDirection: TextDirection.ltr,
        child: Material(
          child: DropdownButtonFormField<int?>(
            decoration: const InputDecoration(labelText: 'labelText'),
            initialValue: value,
            hint: const Text('hint'),
            onChanged: onChanged,
            items: const <DropdownMenuItem<int?>>[],
          ),
        ),
      ),
    );

    expect(value, null); // hint shown.
    final Offset hintEmptyLabel = tester.getTopLeft(find.text('labelText'));
    expect(hintEmptyLabel, const Offset(0.0, 8.0));
  });

  testWidgets('label position test - no hint shown: enable + no selected + disabledHint', (
    WidgetTester tester,
  ) async {
    int? value;

    await tester.pumpWidget(
      TestApp(
        textDirection: TextDirection.ltr,
        child: Material(
          child: DropdownButtonFormField<int?>(
            decoration: const InputDecoration(labelText: 'labelText'),
            initialValue: value,
            disabledHint: const Text('disabledHint'),
            onChanged: onChanged,
            items: const <DropdownMenuItem<int?>>[
              DropdownMenuItem<int?>(value: 1, child: Text('One')),
              DropdownMenuItem<int?>(value: 2, child: Text('Two')),
              DropdownMenuItem<int?>(value: 3, child: Text('Three')),
            ],
          ),
        ),
      ),
    );

    expect(value, null);
    final Offset hintEmptyLabel = tester.getTopLeft(find.text('labelText'));
    expect(hintEmptyLabel, const Offset(0.0, 20.0));
  });

  testWidgets('label position test - show selected item: disabled + hint + disabledHint', (
    WidgetTester tester,
  ) async {
    const value = 1;

    await tester.pumpWidget(
      TestApp(
        textDirection: TextDirection.ltr,
        child: Material(
          child: DropdownButtonFormField<int?>(
            decoration: const InputDecoration(labelText: 'labelText'),
            initialValue: value,
            hint: const Text('hint'),
            // onChanged is null by default, so disabled
            disabledHint: const Text('disabledHint'),
            items: const <DropdownMenuItem<int?>>[
              DropdownMenuItem<int?>(value: 1, child: Text('One')),
              DropdownMenuItem<int?>(value: 2, child: Text('Two')),
              DropdownMenuItem<int?>(value: 3, child: Text('Three')),
            ],
          ),
        ),
      ),
    );

    expect(value, 1);
    final Offset hintEmptyLabel = tester.getTopLeft(find.text('labelText'));
    expect(hintEmptyLabel, const Offset(0.0, 8.0));
  });

  // Regression test for https://github.com/flutter/flutter/issues/82910
  testWidgets('null value test', (WidgetTester tester) async {
    int? value = 1;

    await tester.pumpWidget(
      TestApp(
        textDirection: TextDirection.ltr,
        child: Material(
          child: DropdownButtonFormField<int?>(
            decoration: const InputDecoration(labelText: 'labelText'),
            initialValue: value,
            onChanged: (int? newValue) {
              value = newValue;
            },
            items: const <DropdownMenuItem<int?>>[
              DropdownMenuItem<int?>(child: Text('None')),
              DropdownMenuItem<int?>(value: 1, child: Text('One')),
              DropdownMenuItem<int?>(value: 2, child: Text('Two')),
              DropdownMenuItem<int?>(value: 3, child: Text('Three')),
            ],
          ),
        ),
      ),
    );

    expect(value, 1);
    final Offset nonEmptyLabel = tester.getTopLeft(find.text('labelText'));

    // Switch to `null` value item from value 1.
    await tester.tap(find.text('One'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('None').last);
    await tester.pump();

    expect(value, null);
    final Offset nullValueLabel = tester.getTopLeft(find.text('labelText'));
    // The position of the label does not change.
    expect(nonEmptyLabel, nullValueLabel);
  });

  testWidgets('DropdownButtonFormField uses dropdownColor when expanded', (
    WidgetTester tester,
  ) async {
    await checkDropdownFormFieldColor(tester, color: const Color.fromRGBO(120, 220, 70, 0.8));
  });

  testWidgets('DropdownButtonFormField can be focused, and has focusColor', (
    WidgetTester tester,
  ) async {
    tester.binding.focusManager.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    final buttonKey = UniqueKey();
    final focusNode = FocusNode(debugLabel: 'DropdownButtonFormField');
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      buildFrame(
        child: buildDropdownButtonFormField(
          buttonKey: buttonKey,
          onChanged: onChanged,
          focusNode: focusNode,
          autofocus: true,
          decoration: const InputDecoration(filled: true),
        ),
      ),
    );

    await tester.pump(); // Pump a frame for autofocus to take effect.
    expect(focusNode.hasPrimaryFocus, isTrue);

    // Default focus Color from InputDecorator defaults.
    final ThemeData theme = Theme.of(tester.element(find.byType(InputDecorator)));
    expect(
      findInputDecoratorBorderPainter(),
      paints..rrect(style: PaintingStyle.fill, color: theme.colorScheme.surfaceContainerHighest),
    );

    // Focus color from Decoration.
    await tester.pumpWidget(
      buildFrame(
        child: buildDropdownButtonFormField(
          buttonKey: buttonKey,
          onChanged: onChanged,
          focusNode: focusNode,
          decoration: const InputDecoration(filled: true, focusColor: Color(0xFF00FFFF)),
        ),
      ),
    );

    expect(
      findInputDecoratorBorderPainter(),
      paints..rrect(style: PaintingStyle.fill, color: const Color(0xFF00FFFF)),
    );

    // Focus color from focusColor property.
    await tester.pumpWidget(
      buildFrame(
        child: buildDropdownButtonFormField(
          buttonKey: buttonKey,
          onChanged: onChanged,
          focusNode: focusNode,
          decoration: const InputDecoration(filled: true, focusColor: Color(0xFF00FFFF)),
          focusColor: const Color(0xFF00FF00),
        ),
      ),
    );

    expect(
      findInputDecoratorBorderPainter(),
      paints..rrect(style: PaintingStyle.fill, color: const Color(0xFF00FF00)),
    );
  });

  testWidgets('DropdownButtonFormField - default elevation', (WidgetTester tester) async {
    final Key buttonKey = UniqueKey();
    debugDisableShadows = false;
    await tester.pumpWidget(
      buildFrame(
        child: buildDropdownButtonFormField(buttonKey: buttonKey, onChanged: onChanged),
      ),
    );
    await tester.tap(find.byKey(buttonKey));
    await tester.pumpAndSettle();

    final Finder customPaint = find
        .ancestor(of: find.text('one').last, matching: find.byType(CustomPaint))
        .last;

    // Verifying whether or not default elevation(i.e. 8) paints desired shadow
    verifyPaintedShadow(customPaint, 8);
    debugDisableShadows = true;
  });

  testWidgets('DropdownButtonFormField - custom elevation', (WidgetTester tester) async {
    debugDisableShadows = false;
    final Key buttonKeyOne = UniqueKey();
    final Key buttonKeyTwo = UniqueKey();

    await tester.pumpWidget(
      buildFrame(
        child: buildDropdownButtonFormField(
          buttonKey: buttonKeyOne,
          elevation: 16,
          onChanged: onChanged,
        ),
      ),
    );
    await tester.tap(find.byKey(buttonKeyOne));
    await tester.pumpAndSettle();

    final Finder customPaintOne = find
        .ancestor(of: find.text('one').last, matching: find.byType(CustomPaint))
        .last;

    verifyPaintedShadow(customPaintOne, 16);
    await tester.tap(find.text('one').last);
    await tester.pumpWidget(
      buildFrame(
        child: buildDropdownButtonFormField(
          buttonKey: buttonKeyTwo,
          elevation: 24,
          onChanged: onChanged,
        ),
      ),
    );
    await tester.tap(find.byKey(buttonKeyTwo));
    await tester.pumpAndSettle();

    final Finder customPaintTwo = find
        .ancestor(of: find.text('one').last, matching: find.byType(CustomPaint))
        .last;

    verifyPaintedShadow(customPaintTwo, 24);
    debugDisableShadows = true;
  });
}

// Scales small font sizes more than large ones, like the nonlinear font
// scaling on Android 14 and above.
final class _NonlinearTextScaler extends TextScaler {
  const _NonlinearTextScaler();

  @override
  double scale(double fontSize) {
    return fontSize <= 16.0 ? fontSize * 2.0 : 32.0 + (fontSize - 16.0) * 0.5;
  }

  @override
  double get textScaleFactor => 2.0;
}
