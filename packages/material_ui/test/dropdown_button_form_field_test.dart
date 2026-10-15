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

  testWidgets('DropdownButtonFormField with autovalidation test', (WidgetTester tester) async {
    String? value = 'one';
    var validateCalled = 0;

    await tester.pumpWidget(
      StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          return MaterialApp(
            home: Material(
              child: DropdownButtonFormField<String>(
                initialValue: value,
                hint: const Text('Select Value'),
                decoration: const InputDecoration(prefixIcon: Icon(Icons.fastfood)),
                items: menuItems.map((String value) {
                  return DropdownMenuItem<String>(value: value, child: Text(value));
                }).toList(),
                onChanged: (String? newValue) {
                  setState(() {
                    value = newValue;
                  });
                },
                validator: (String? currentValue) {
                  validateCalled++;
                  return currentValue == null ? 'Must select value' : null;
                },
                autovalidateMode: AutovalidateMode.always,
              ),
            ),
          );
        },
      ),
    );

    expect(validateCalled, 1);
    expect(value, equals('one'));
    await tester.tap(find.text('one'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('three').last);
    await tester.pump();
    expect(validateCalled, 2);
    await tester.pumpAndSettle();
    expect(value, equals('three'));
  });

  testWidgets('DropdownButtonFormField arrow icon aligns with the edge of button when expanded', (
    WidgetTester tester,
  ) async {
    final Key buttonKey = UniqueKey();

    // There shouldn't be overflow when expanded although list contains longer items.
    final items = <String>[
      '1234567890',
      'abcdefghijklmnopqrstuvwxyz1234567890abcdefghijklmnopqrstuvwxyz1234567890',
    ];

    await tester.pumpWidget(
      buildFrame(
        child: buildDropdownButtonFormField(
          buttonKey: buttonKey,
          initialValue: '1234567890',
          isExpanded: true,
          onChanged: onChanged,
          items: items,
        ),
      ),
    );
    final RenderBox buttonBox = tester.renderObject<RenderBox>(find.byKey(buttonKey));
    expect(buttonBox.attached, isTrue);

    final RenderBox arrowIcon = tester.renderObject<RenderBox>(find.byIcon(Icons.arrow_drop_down));
    expect(arrowIcon.attached, isTrue);

    // Arrow icon should be aligned with far right of button when expanded
    expect(
      arrowIcon.localToGlobal(Offset.zero).dx,
      buttonBox.size.centerRight(Offset(-arrowIcon.size.width, 0.0)).dx,
    );
  });

  testWidgets('DropdownButtonFormField with isDense:true aligns selected menu item', (
    WidgetTester tester,
  ) async {
    final Key buttonKey = UniqueKey();

    await tester.pumpWidget(
      buildFrame(
        child: buildDropdownButtonFormField(
          buttonKey: buttonKey,
          onChanged: onChanged,
          isDense: true,
        ),
      ),
    );
    final RenderBox buttonBox = tester.renderObject<RenderBox>(find.byKey(buttonKey));
    expect(buttonBox.attached, isTrue);

    await tester.tap(find.text('two'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1)); // finish the menu animation

    // The selected dropdown item is both in menu we just popped up, and in
    // the IndexedStack contained by the dropdown button. Both of them should
    // have the same vertical center as the button.
    final List<RenderBox> itemBoxes = tester
        .renderObjectList<RenderBox>(find.byKey(const ValueKey<String>('two')))
        .toList();
    expect(itemBoxes.length, equals(2));

    // When isDense is true, the button's height is reduced. The menu items'
    // heights are not.
    final List<double> itemBoxesHeight = itemBoxes
        .map<double>((RenderBox box) => box.size.height)
        .toList();
    final double menuItemHeight = itemBoxesHeight.reduce(math.max);
    expect(menuItemHeight, greaterThanOrEqualTo(buttonBox.size.height));

    for (final itemBox in itemBoxes) {
      expect(itemBox.attached, isTrue);
      final Offset buttonBoxCenter = buttonBox.size.center(buttonBox.localToGlobal(Offset.zero));
      final Offset itemBoxCenter = itemBox.size.center(itemBox.localToGlobal(Offset.zero));
      expect(buttonBoxCenter.dy, equals(itemBoxCenter.dy));
    }
  });

  // Regression test for https://github.com/flutter/flutter/issues/159971.
  testWidgets('DropdownButtonFormField does not clip large scale text', (
    WidgetTester tester,
  ) async {
    final Key buttonKey = UniqueKey();
    const value = 'two';
    const scaleFactor = 3.0;

    final List<DropdownMenuItem<String>> dropdownItems = [
      for (final item in menuItems)
        DropdownMenuItem<String>(
          key: ValueKey<String>(item),
          value: item,
          child: Text(item, key: ValueKey<String>('${item}Text')),
        ),
    ];

    await tester.pumpWidget(
      TestApp(
        textDirection: TextDirection.ltr,
        child: Builder(
          builder: (BuildContext context) {
            return MediaQuery.withClampedTextScaling(
              minScaleFactor: scaleFactor,
              maxScaleFactor: scaleFactor,
              child: Material(
                child: Center(
                  child: DropdownButtonFormField<String>(
                    key: buttonKey,
                    initialValue: value,
                    onChanged: onChanged,
                    items: dropdownItems,
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );

    final BuildContext context = tester.element(find.byType(DropdownButton<String>));
    final TextStyle style = Theme.of(context).textTheme.titleMedium!;
    final double lineHeight = style.fontSize! * style.height!; // 16 * 1.5 = 24
    final double labelHeight = lineHeight * scaleFactor; // 24 * 3.0 = 72
    const decorationVerticalPadding = 16.0;
    final RenderBox box = tester.renderObject<RenderBox>(find.byType(DropdownButton<String>));
    expect(box.size.height, labelHeight + decorationVerticalPadding);
  });

  // Regression test for https://github.com/flutter/flutter/issues/159971.
  testWidgets('DropdownButtonFormField with custom text style does not clip large scale text', (
    WidgetTester tester,
  ) async {
    final Key buttonKey = UniqueKey();
    const value = 'two';
    const scaleFactor = 3.0;
    const double fontSize = 22;
    const fontHeight = 1.5;

    await tester.pumpWidget(
      TestApp(
        textDirection: TextDirection.ltr,
        child: Builder(
          builder: (BuildContext context) => MediaQuery.withClampedTextScaling(
            minScaleFactor: scaleFactor,
            maxScaleFactor: scaleFactor,
            child: Material(
              child: Center(
                child: DropdownButtonFormField<String>(
                  key: buttonKey,
                  initialValue: value,
                  onChanged: onChanged,
                  style: const TextStyle(fontSize: fontSize, height: fontHeight),
                  items: menuItems.map<DropdownMenuItem<String>>((String item) {
                    return DropdownMenuItem<String>(
                      key: ValueKey<String>(item),
                      value: item,
                      child: Text(item, key: ValueKey<String>('${item}Text')),
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
        ),
      ),
    );

    const double lineHeight = fontSize * fontHeight; // 22 * 1.5 = 33
    const double labelHeight = lineHeight * scaleFactor; // 33 * 3.0 = 99
    const decorationVerticalPadding = 16.0;
    final RenderBox box = tester.renderObject<RenderBox>(find.byType(DropdownButton<String>));
    expect(box.size.height, labelHeight + decorationVerticalPadding);
  });

  // Regression test for https://github.com/flutter/flutter/issues/136649.
  testWidgets(
    'DropdownButtonFormField does not clip text when its line height is taller than estimated',
    (WidgetTester tester) async {
      const value = 'two';
      const fontSize = 40.0;

      await tester.pumpWidget(
        TestApp(
          textDirection: TextDirection.ltr,
          child: Theme(
            // When the style does not define a height, the line height of the
            // text is defined by the font. The line height of the test font is
            // equal to its font size, so a theme line height smaller than 1.0
            // simulates a font whose line height is taller than estimated from
            // the theme, such as a custom font in Material 2.
            data: ThemeData(textTheme: const TextTheme(titleMedium: TextStyle(height: 0.75))),
            child: Material(
              child: Center(
                child: DropdownButtonFormField<String>(
                  initialValue: value,
                  onChanged: onChanged,
                  style: const TextStyle(fontSize: fontSize),
                  items: menuItems.map<DropdownMenuItem<String>>((String item) {
                    return DropdownMenuItem<String>(value: item, child: Text(item));
                  }).toList(),
                ),
              ),
            ),
          ),
        ),
      );

      // The selected item's text is not clipped.
      expect(tester.getSize(find.text(value)).height, fontSize);
      const decorationVerticalPadding = 16.0;
      final RenderBox box = tester.renderObject<RenderBox>(find.byType(DropdownButton<String>));
      expect(box.size.height, fontSize + decorationVerticalPadding);
    },
  );

  // Regression test for https://github.com/flutter/flutter/issues/136649.
  testWidgets('DropdownButtonFormField does not clip text with a nonlinear text scaler', (
    WidgetTester tester,
  ) async {
    const value = 'two';

    await tester.pumpWidget(
      TestApp(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(textScaler: _NonlinearTextScaler()),
          child: Material(
            child: Center(
              child: DropdownButtonFormField<String>(
                initialValue: value,
                onChanged: onChanged,
                items: menuItems.map<DropdownMenuItem<String>>((String item) {
                  return DropdownMenuItem<String>(value: item, child: Text(item));
                }).toList(),
              ),
            ),
          ),
        ),
      ),
    );

    final BuildContext context = tester.element(find.byType(DropdownButton<String>));
    final TextStyle style = Theme.of(context).textTheme.titleMedium!;
    // Only the font size is scaled, the line height is the scaled font size
    // multiplied by the style's height: 32 * 1.5 = 48.
    final double lineHeight = const _NonlinearTextScaler().scale(style.fontSize!) * style.height!;
    // The selected item's text is not clipped.
    expect(tester.getSize(find.text(value)).height, lineHeight);
    const decorationVerticalPadding = 16.0;
    final RenderBox box = tester.renderObject<RenderBox>(find.byType(DropdownButton<String>));
    expect(box.size.height, lineHeight + decorationVerticalPadding);
  });

  testWidgets('DropdownButtonFormField.isDense is true by default', (WidgetTester tester) async {
    // Regression test for https://github.com/flutter/flutter/issues/46844
    final Key buttonKey = UniqueKey();
    const value = 'two';

    await tester.pumpWidget(
      TestApp(
        textDirection: TextDirection.ltr,
        child: Material(
          child: Center(
            child: DropdownButtonFormField<String>(
              key: buttonKey,
              initialValue: value,
              onChanged: onChanged,
              items: menuItems.map<DropdownMenuItem<String>>((String item) {
                return DropdownMenuItem<String>(
                  key: ValueKey<String>(item),
                  value: item,
                  child: Text(item, key: ValueKey<String>('${item}Text')),
                );
              }).toList(),
            ),
          ),
        ),
      ),
    );

    final RenderBox box = tester.renderObject<RenderBox>(find.byType(DropdownButton<String>));
    expect(box.size.height, 48.0);
  });

  testWidgets('DropdownButtonFormField - custom text style', (WidgetTester tester) async {
    const value = 'foo';
    final itemKey = UniqueKey();

    await tester.pumpWidget(
      TestApp(
        textDirection: TextDirection.ltr,
        child: Material(
          child: DropdownButtonFormField<String>(
            initialValue: value,
            items: <DropdownMenuItem<String>>[
              DropdownMenuItem<String>(key: itemKey, value: 'foo', child: const Text(value)),
            ],
            onChanged: onChanged,
            style: const TextStyle(color: Colors.amber, fontSize: 20.0),
          ),
        ),
      ),
    );

    final RichText richText = tester.widget<RichText>(
      find.descendant(of: find.byKey(itemKey), matching: find.byType(RichText)),
    );

    expect(richText.text.style!.color, Colors.amber);
    expect(richText.text.style!.fontSize, 20.0);
  });

  testWidgets(
    'DropdownButtonFormField - disabledHint displays when the items list is empty, when items is null',
    (WidgetTester tester) async {
      final Key buttonKey = UniqueKey();

      Widget build({List<String>? items}) {
        return buildFrame(
          child: buildDropdownButtonFormField(
            items: items,
            buttonKey: buttonKey,
            initialValue: null,
            hint: const Text('enabled'),
            disabledHint: const Text('disabled'),
          ),
        );
      }

      // [disabledHint] should display when [items] is null
      await tester.pumpWidget(build());
      expect(find.text('enabled'), findsNothing);
      expect(find.text('disabled'), findsOneWidget);

      // [disabledHint] should display when [items] is an empty list.
      await tester.pumpWidget(build(items: <String>[]));
      expect(find.text('enabled'), findsNothing);
      expect(find.text('disabled'), findsOneWidget);
    },
  );

  testWidgets('DropdownButtonFormField - hint displays when the items list is '
      'empty, items is null, and disabledHint is null', (WidgetTester tester) async {
    final Key buttonKey = UniqueKey();

    Widget build({List<String>? items}) {
      return buildFrame(
        child: buildDropdownButtonFormField(
          items: items,
          buttonKey: buttonKey,
          initialValue: null,
          hint: const Text('hint used when disabled'),
        ),
      );
    }

    // [hint] should display when [items] is null and [disabledHint] is not defined
    await tester.pumpWidget(build());
    expect(find.text('hint used when disabled'), findsOneWidget);

    // [hint] should display when [items] is an empty list and [disabledHint] is not defined.
    await tester.pumpWidget(build(items: <String>[]));
    expect(find.text('hint used when disabled'), findsOneWidget);
  });

  testWidgets('DropdownButtonFormField - disabledHint is null by default', (
    WidgetTester tester,
  ) async {
    final Key buttonKey = UniqueKey();

    Widget build({List<String>? items}) {
      return buildFrame(
        child: buildDropdownButtonFormField(
          items: items,
          buttonKey: buttonKey,
          initialValue: null,
          hint: const Text('hint used when disabled'),
        ),
      );
    }

    // [hint] should display when [items] is null and [disabledHint] is not defined
    await tester.pumpWidget(build());
    expect(find.text('hint used when disabled'), findsOneWidget);

    // [hint] should display when [items] is an empty list and [disabledHint] is not defined.
    await tester.pumpWidget(build(items: <String>[]));
    expect(find.text('hint used when disabled'), findsOneWidget);
  });

  testWidgets('DropdownButtonFormField - disabledHint is null by default', (
    WidgetTester tester,
  ) async {
    final Key buttonKey = UniqueKey();

    Widget build({List<String>? items}) {
      return buildFrame(
        child: buildDropdownButtonFormField(
          items: items,
          buttonKey: buttonKey,
          initialValue: null,
          hint: const Text('hint used when disabled'),
        ),
      );
    }

    // [hint] should display when [items] is null and [disabledHint] is not defined
    await tester.pumpWidget(build());
    expect(find.text('hint used when disabled'), findsOneWidget);

    // [hint] should display when [items] is an empty list and [disabledHint] is not defined.
    await tester.pumpWidget(build(items: <String>[]));
    expect(find.text('hint used when disabled'), findsOneWidget);
  });

  testWidgets('DropdownButtonFormField - disabledHint displays when onChanged is null', (
    WidgetTester tester,
  ) async {
    final Key buttonKey = UniqueKey();

    Widget build({List<String>? items, ValueChanged<String?>? onChanged}) {
      return buildFrame(
        child: buildDropdownButtonFormField(
          items: items,
          buttonKey: buttonKey,
          initialValue: null,
          onChanged: onChanged,
          hint: const Text('enabled'),
          disabledHint: const Text('disabled'),
        ),
      );
    }

    await tester.pumpWidget(build(items: menuItems));
    expect(find.text('enabled'), findsNothing);
    expect(find.text('disabled'), findsOneWidget);
  });

  testWidgets('DropdownButtonFormField - disabled hint should be of same size as enabled hint', (
    WidgetTester tester,
  ) async {
    final Key buttonKey = UniqueKey();

    Widget build({List<String>? items}) {
      return buildFrame(
        child: buildDropdownButtonFormField(
          items: items,
          buttonKey: buttonKey,
          initialValue: null,
          hint: const Text('enabled'),
          disabledHint: const Text('disabled'),
        ),
      );
    }

    await tester.pumpWidget(build());
    final RenderBox disabledHintBox = tester.renderObject<RenderBox>(find.byKey(buttonKey));

    await tester.pumpWidget(build(items: menuItems));
    final RenderBox enabledHintBox = tester.renderObject<RenderBox>(find.byKey(buttonKey));
    expect(
      enabledHintBox.localToGlobal(Offset.zero),
      equals(disabledHintBox.localToGlobal(Offset.zero)),
    );
    expect(enabledHintBox.size, equals(disabledHintBox.size));
  });

  testWidgets('DropdownButtonFormField - Custom icon size and colors', (WidgetTester tester) async {
    final Key iconKey = UniqueKey();
    final customIcon = Icon(Icons.assessment, key: iconKey);

    await tester.pumpWidget(
      buildFrame(
        child: buildDropdownButtonFormField(
          icon: customIcon,
          iconSize: 30.0,
          iconEnabledColor: Colors.pink,
          iconDisabledColor: Colors.orange,
          onChanged: onChanged,
        ),
      ),
    );

    // test for size
    final RenderBox icon = tester.renderObject(find.byKey(iconKey));
    expect(icon.size, const Size(30.0, 30.0));

    // test for enabled color
    final RichText enabledRichText = tester.widget<RichText>(_iconRichText(iconKey));
    expect(enabledRichText.text.style!.color, Colors.pink);

    // test for disabled color
    await tester.pumpWidget(
      buildFrame(
        child: buildDropdownButtonFormField(
          icon: customIcon,
          iconSize: 30.0,
          iconEnabledColor: Colors.pink,
          iconDisabledColor: Colors.orange,
          items: null,
        ),
      ),
    );

    final RichText disabledRichText = tester.widget<RichText>(_iconRichText(iconKey));
    expect(disabledRichText.text.style!.color, Colors.orange);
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

  testWidgets('DropdownButtonFormField does not allow duplicate item values', (
    WidgetTester tester,
  ) async {
    final List<DropdownMenuItem<String>> itemsWithDuplicateValues = <String>['a', 'b', 'c', 'c']
        .map<DropdownMenuItem<String>>((String value) {
          return DropdownMenuItem<String>(value: value, child: Text(value));
        })
        .toList();

    await expectLater(
      () => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DropdownButtonFormField<String>(
              initialValue: 'c',
              onChanged: (String? newValue) {},
              items: itemsWithDuplicateValues,
            ),
          ),
        ),
      ),
      throwsA(
        isAssertionError.having(
          (AssertionError error) => error.toString(),
          '.toString()',
          contains("There should be exactly one item with [DropdownButton]'s value"),
        ),
      ),
    );
  });

  testWidgets('DropdownButtonFormField value should only appear in one menu item', (
    WidgetTester tester,
  ) async {
    final List<DropdownMenuItem<String>> itemsWithDuplicateValues = <String>['a', 'b', 'c', 'd']
        .map<DropdownMenuItem<String>>((String value) {
          return DropdownMenuItem<String>(value: value, child: Text(value));
        })
        .toList();

    await expectLater(
      () => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DropdownButtonFormField<String>(
              value: 'e',
              onChanged: (String? newValue) {},
              items: itemsWithDuplicateValues,
            ),
          ),
        ),
      ),
      throwsA(
        isAssertionError.having(
          (AssertionError error) => error.toString(),
          '.toString()',
          contains("There should be exactly one item with [DropdownButton]'s value"),
        ),
      ),
    );
  });

  testWidgets('DropdownButtonFormField - selectedItemBuilder builds custom buttons', (
    WidgetTester tester,
  ) async {
    const items = <String>['One', 'Two', 'Three'];
    String? selectedItem = items[0];

    await tester.pumpWidget(
      StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          return MaterialApp(
            home: Scaffold(
              body: DropdownButtonFormField<String>(
                initialValue: selectedItem,
                onChanged: (String? string) => setState(() => selectedItem = string),
                selectedItemBuilder: (BuildContext context) {
                  var index = 0;
                  return items.map((String string) {
                    index += 1;
                    return Text('$string as an Arabic numeral: $index');
                  }).toList();
                },
                items: items.map((String string) {
                  return DropdownMenuItem<String>(value: string, child: Text(string));
                }).toList(),
              ),
            ),
          );
        },
      ),
    );

    expect(find.text('One as an Arabic numeral: 1'), findsOneWidget);
    await tester.tap(find.text('One as an Arabic numeral: 1'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Two'));
    await tester.pumpAndSettle();
    expect(find.text('Two as an Arabic numeral: 2'), findsOneWidget);
  });

  testWidgets('DropdownButtonFormField onTap callback is called when defined', (
    WidgetTester tester,
  ) async {
    var dropdownButtonTapCounter = 0;
    String? value = 'one';
    void onChanged(String? newValue) {
      value = newValue;
    }

    void onTap() {
      dropdownButtonTapCounter += 1;
    }

    Widget build() {
      return buildFrame(
        child: buildDropdownButtonFormField(
          initialValue: value,
          onChanged: onChanged,
          onTap: onTap,
        ),
      );
    }

    await tester.pumpWidget(build());

    expect(dropdownButtonTapCounter, 0);

    // Tap dropdown button.
    await tester.tap(find.text('one'));
    await tester.pumpAndSettle();

    expect(value, equals('one'));
    expect(dropdownButtonTapCounter, 1); // Should update counter.

    // Tap dropdown menu item.
    await tester.tap(find.text('three').last);
    await tester.pumpAndSettle();

    expect(value, equals('three'));
    expect(dropdownButtonTapCounter, 1); // Should not change.

    // Tap dropdown button again.
    await tester.tap(find.text('three'));
    await tester.pumpAndSettle();

    expect(value, equals('three'));
    expect(dropdownButtonTapCounter, 2); // Should update counter.

    // Tap dropdown menu item.
    await tester.tap(find.text('two').last);
    await tester.pumpAndSettle();

    expect(value, equals('two'));
    expect(dropdownButtonTapCounter, 2); // Should not change.
  });

  testWidgets('DropdownButtonFormField should re-render if initialValue parameter changes', (
    WidgetTester tester,
  ) async {
    var currentValue = 'two';

    await tester.pumpWidget(
      StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          return MaterialApp(
            home: Material(
              child: DropdownButtonFormField<String>(
                initialValue: currentValue,
                onChanged: onChanged,
                items: menuItems.map((String value) {
                  return DropdownMenuItem<String>(
                    value: value,
                    child: Text(value),
                    onTap: () {
                      setState(() {
                        currentValue = value;
                      });
                    },
                  );
                }).toList(),
              ),
            ),
          );
        },
      ),
    );

    // Make sure the rendered text value matches the initial state value.
    expect(currentValue, equals('two'));
    expect(find.text(currentValue), findsOneWidget);

    // Tap the DropdownButtonFormField widget
    await tester.tap(find.text(currentValue));
    await tester.pumpAndSettle();

    // Tap the first dropdown menu item.
    await tester.tap(find.text('one').last);
    await tester.pumpAndSettle();

    // Make sure the rendered text value matches the updated state value.
    expect(currentValue, equals('one'));
    expect(find.text(currentValue), findsOneWidget);
  });

  testWidgets('DropdownButtonFormField autovalidateMode is passed to super', (
    WidgetTester tester,
  ) async {
    var validateCalled = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Center(
            child: DropdownButtonFormField<String>(
              autovalidateMode: AutovalidateMode.always,
              items: menuItems.map((String value) {
                return DropdownMenuItem<String>(value: value, child: Text(value));
              }).toList(),
              onChanged: onChanged,
              validator: (String? value) {
                validateCalled++;
                return null;
              },
            ),
          ),
        ),
      ),
    );

    expect(validateCalled, 1);
  });

  testWidgets('DropdownButtonFormField - Custom button alignment', (WidgetTester tester) async {
    await tester.pumpWidget(
      buildFrame(
        child: buildDropdownButtonFormField(
          buttonAlignment: AlignmentDirectional.center,
          items: <String>['one'],
          initialValue: 'one',
        ),
      ),
    );

    final RenderBox buttonBox = tester.renderObject<RenderBox>(find.byType(IndexedStack));
    final RenderBox selectedItemBox = tester.renderObject(find.text('one'));

    // Should be center-center aligned.
    expect(
      buttonBox.localToGlobal(Offset(buttonBox.size.width / 2.0, buttonBox.size.height / 2.0)),
      selectedItemBox.localToGlobal(
        Offset(selectedItemBox.size.width / 2.0, selectedItemBox.size.height / 2.0),
      ),
    );
  });

  testWidgets('DropdownButtonFormField onChanged is called when the form is reset', (
    WidgetTester tester,
  ) async {
    // Regression test for https://github.com/flutter/flutter/issues/123009.
    final stateKey = GlobalKey<FormFieldState<String>>();
    final formKey = GlobalKey<FormState>();
    String? value;

    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Form(
            key: formKey,
            child: DropdownButtonFormField<String>(
              key: stateKey,
              initialValue: 'One',
              items: <String>['One', 'Two', 'Free', 'Four'].map<DropdownMenuItem<String>>((
                String value,
              ) {
                return DropdownMenuItem<String>(value: value, child: Text(value));
              }).toList(),
              onChanged: (String? newValue) {
                value = newValue;
              },
            ),
          ),
        ),
      ),
    );

    // Initial value is 'One'.
    expect(value, isNull);
    expect(stateKey.currentState!.value, equals('One'));

    // Select 'Two'.
    await tester.tap(find.text('One'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Two').last);
    await tester.pumpAndSettle();
    expect(value, equals('Two'));
    expect(stateKey.currentState!.value, equals('Two'));

    // Should be back to 'One' when the form is reset.
    formKey.currentState!.reset();
    expect(value, equals('One'));
    expect(stateKey.currentState!.value, equals('One'));
  });

  testWidgets('DropdownButtonFormField with onChanged set to null does not throw on form reset', (
    WidgetTester tester,
  ) async {
    // Regression test for https://github.com/flutter/flutter/issues/146335.
    final stateKey = GlobalKey<FormFieldState<String>>();
    final formKey = GlobalKey<FormState>();

    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Form(
            key: formKey,
            child: DropdownButtonFormField<String>(
              key: stateKey,
              initialValue: 'One',
              items: <String>['One', 'Two', 'Free', 'Four'].map<DropdownMenuItem<String>>((
                String value,
              ) {
                return DropdownMenuItem<String>(value: value, child: Text(value));
              }).toList(),
            ),
          ),
        ),
      ),
    );

    // Reset the form.
    formKey.currentState!.reset();

    expect(tester.takeException(), isNull);
  });

  // Regression test for https://github.com/flutter/flutter/issues/106659.
  testWidgets('DropdownButtonFormField - Error visual logic is delegated to InputDecorator', (
    WidgetTester tester,
  ) async {
    final formKey = GlobalKey<FormState>();

    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Form(
            key: formKey,
            child: DropdownButtonFormField<String>(
              items: menuItems.map((String value) {
                return DropdownMenuItem<String>(value: value, child: Text(value));
              }).toList(),
              onChanged: onChanged,
              validator: (String? v) => 'Required',
              onTap: () {
                formKey.currentState!.validate();
              },
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(InputDecorator));
    await tester.pump();

    // Check InputDecorator state because DropdownButtonFormField delegates
    // visual logic to the InputDecorator.
    final InputDecorator inputDecorator = tester.widget(find.byType(InputDecorator));
    expect(inputDecorator.isFocused, true);
    expect(inputDecorator.decoration.errorText, 'Required');
  });

  // Regression test for https://github.com/flutter/flutter/issues/135292.
  testWidgets('DropdownButtonFormField - Widget returned by errorBuilder is shown', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: DropdownButtonFormField<String>(
            items: menuItems.map((String value) {
              return DropdownMenuItem<String>(value: value, child: Text(value));
            }).toList(),
            onChanged: onChanged,
            autovalidateMode: AutovalidateMode.always,
            validator: (String? v) => 'Required',
            errorBuilder: (BuildContext context, String errorText) => Text('**$errorText**'),
          ),
        ),
      ),
    );

    await tester.pump();

    expect(find.text('**Required**'), findsOneWidget);
  });

  testWidgets(
    'DropdownButtonFormField - ButtonTheme.alignedDropdown does not affect the field content position',
    (WidgetTester tester) async {
      Widget buildFrame({required bool alignedDropdown, required TextDirection textDirection}) {
        return MaterialApp(
          home: Directionality(
            textDirection: textDirection,
            child: ButtonTheme(
              alignedDropdown: alignedDropdown,
              child: Material(
                child: DropdownButtonFormField<String>(
                  initialValue: menuItems.first,
                  items: menuItems.map((String value) {
                    return DropdownMenuItem<String>(value: value, child: Text(value));
                  }).toList(),
                  onChanged: onChanged,
                ),
              ),
            ),
          ),
        );
      }

      final Finder findSelectedValue = find.text(menuItems.first).first;

      await tester.pumpWidget(buildFrame(alignedDropdown: false, textDirection: TextDirection.ltr));
      Rect contentRectForUnalignedDropdown = tester.getRect(findSelectedValue);

      // When alignedDropdown is true, the content should be at the same position.
      await tester.pumpWidget(buildFrame(alignedDropdown: true, textDirection: TextDirection.ltr));
      expect(tester.getRect(findSelectedValue), contentRectForUnalignedDropdown);

      await tester.pumpWidget(buildFrame(alignedDropdown: false, textDirection: TextDirection.rtl));
      contentRectForUnalignedDropdown = tester.getRect(findSelectedValue);

      // When alignedDropdown is true, the content should be at the same position.
      await tester.pumpWidget(buildFrame(alignedDropdown: true, textDirection: TextDirection.rtl));
      expect(tester.getRect(findSelectedValue), contentRectForUnalignedDropdown);
    },
  );

  testWidgets(
    'DropdownButtonFormField - isValid returns false when forceErrorText is set and changes error display',
    (WidgetTester tester) async {
      final fieldKey1 = GlobalKey<FormFieldState<String>>();
      final fieldKey2 = GlobalKey<FormFieldState<String>>();
      const forceErrorText = 'Forcing error.';
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Center(
                child: Material(
                  child: Form(
                    child: ListView(
                      children: <Widget>[
                        DropdownButtonFormField<String>(
                          key: fieldKey1,
                          items: menuItems.map((String value) {
                            return DropdownMenuItem<String>(value: value, child: Text(value));
                          }).toList(),
                          autovalidateMode: AutovalidateMode.disabled,
                        ),
                        DropdownButtonFormField<String>(
                          key: fieldKey2,
                          items: menuItems.map((String value) {
                            return DropdownMenuItem<String>(value: value, child: Text(value));
                          }).toList(),
                          forceErrorText: forceErrorText,
                          onChanged: onChanged,
                          autovalidateMode: AutovalidateMode.disabled,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      expect(fieldKey1.currentState!.isValid, isTrue);
      expect(fieldKey1.currentState!.hasError, isFalse);
      expect(fieldKey2.currentState!.isValid, isFalse);
      expect(fieldKey2.currentState!.hasError, isTrue);
    },
  );

  testWidgets(
    'DropdownButtonFormField - forceErrorText overrides InputDecoration.error when both are provided',
    (WidgetTester tester) async {
      const forceErrorText = 'Forcing error';
      const decorationErrorText = 'Decoration';

      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(),
            child: Directionality(
              textDirection: TextDirection.ltr,
              child: Center(
                child: Material(
                  child: Form(
                    child: DropdownButtonFormField<String>(
                      items: menuItems.map<DropdownMenuItem<String>>((String value) {
                        return DropdownMenuItem<String>(value: value, child: Text(value));
                      }).toList(),
                      decoration: const InputDecoration(errorText: decorationErrorText),
                      forceErrorText: forceErrorText,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      expect(find.text(forceErrorText), findsOne);
      expect(find.text(decorationErrorText), findsNothing);
    },
  );

  testWidgets('DropdownButtonFormField closes when barrier is tapped by default', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DropdownButtonFormField<String>(
            initialValue: 'first',
            items: const <DropdownMenuItem<String>>[
              DropdownMenuItem<String>(enabled: false, child: Text('disabled')),
              DropdownMenuItem<String>(value: 'first', child: Text('first')),
              DropdownMenuItem<String>(value: 'second', child: Text('second')),
            ],
            onChanged: onChanged,
          ),
        ),
      ),
    );

    // Open dropdown.
    await tester.tap(find.text('first').hitTestable());
    await tester.pumpAndSettle();

    // Tap on the barrier.
    await tester.tapAt(const Offset(400, 400));
    await tester.pumpAndSettle();

    // The dropdown should be closed, i.e., there should be no widget with 'second' text.
    expect(find.text('second'), findsNothing);
  });

  testWidgets('DropdownButtonFormField does not close when barrier dismissible set to false', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: DropdownButtonFormField<String>(
            initialValue: 'first',
            barrierDismissible: false,
            items: const <DropdownMenuItem<String>>[
              DropdownMenuItem<String>(enabled: false, child: Text('disabled')),
              DropdownMenuItem<String>(value: 'first', child: Text('first')),
              DropdownMenuItem<String>(value: 'second', child: Text('second')),
            ],
            onChanged: onChanged,
          ),
        ),
      ),
    );

    // Open dropdown.
    await tester.tap(find.text('first').hitTestable());
    await tester.pumpAndSettle();

    // Tap on the barrier.
    await tester.tapAt(const Offset(400, 400));
    await tester.pumpAndSettle();

    // The dropdown should still be open, i.e., there should be one widget with 'second' text.
    expect(find.text('second'), findsOneWidget);
  });

  // Regression test for https://github.com/flutter/flutter/issues/157074.
  testWidgets('DropdownButtonFormField icon is aligned with label text', (
    WidgetTester tester,
  ) async {
    const labelText = 'Label Text';
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: DropdownButtonFormField<String>(
              decoration: const InputDecoration(labelText: labelText),
              items: <String>['One', 'Two'].map<DropdownMenuItem<String>>((String value) {
                return DropdownMenuItem<String>(value: value, child: Text(value));
              }).toList(),
              onChanged: (String? value) {},
            ),
          ),
        ),
      ),
    );

    expect(tester.getCenter(find.text(labelText)).dy, tester.getCenter(find.byType(Icon).last).dy);
  });

  testWidgets('DropdownButtonFormField has expected default mouse cursor on hover', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: DropdownButtonFormField<String>(
              items: <String>['One', 'Two'].map<DropdownMenuItem<String>>((String value) {
                return DropdownMenuItem<String>(value: value, child: Text(value));
              }).toList(),
              onChanged: (String? value) {},
            ),
          ),
        ),
      ),
    );

    final TestGesture gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer();
    addTearDown(gesture.removePointer);

    expect(
      RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
      SystemMouseCursors.basic,
    );

    await gesture.moveTo(tester.getCenter(find.byType(DropdownButtonFormField<String>)));
    await tester.pump();

    expect(
      RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
      kIsWeb ? SystemMouseCursors.click : SystemMouseCursors.basic,
    );
  }, tags: 'reduced-web-test-set');

  testWidgets('DropdownButtonFormField has expected mouse cursor when explicitly configured', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: DropdownButtonFormField<String>(
              mouseCursor: SystemMouseCursors.cell,
              items: <String>['One', 'Two'].map<DropdownMenuItem<String>>((String value) {
                return DropdownMenuItem<String>(value: value, child: Text(value));
              }).toList(),
              onChanged: (String? value) {},
            ),
          ),
        ),
      ),
    );

    final TestGesture gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(
      location: tester.getCenter(find.byType(DropdownButtonFormField<String>)),
    );
    addTearDown(gesture.removePointer);

    expect(
      RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
      SystemMouseCursors.cell,
    );
  });

  testWidgets(
    'DropdownButtonFormField asserts when both errorBuilder and decoration.errorText are provided',
    (WidgetTester tester) async {
      expect(
        () => DropdownButtonFormField<String>(
          items: const <DropdownMenuItem<String>>[],
          onChanged: (String? value) {},
          decoration: const InputDecoration(errorText: 'Decoration error'),
          errorBuilder: (BuildContext context, String errorText) {
            return Text(errorText);
          },
        ),
        throwsAssertionError,
      );
    },
  );

  testWidgets('DropdownButtonFormField selectedItemBuilder length must match items length', (
    WidgetTester tester,
  ) async {
    // Regression test for https://github.com/flutter/flutter/issues/92773
    final List<DropdownMenuItem<String>> items = <String>['a', 'b']
        .map<DropdownMenuItem<String>>(
          (String value) => DropdownMenuItem<String>(value: value, child: Text(value)),
        )
        .toList();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox.shrink(
              child: DropdownButtonFormField<String>(
                onChanged: onChanged,
                items: items,
                selectedItemBuilder: (BuildContext context) {
                  return <Widget>[const Text('a')];
                },
              ),
            ),
          ),
        ),
      ),
    );

    expect(
      (tester.takeException() as AssertionError).message,
      'The selectedItemBuilder must return a list of widgets with the same length as the items list.\n'
      'Currently, selectedItemBuilder returns a list of length 1, but items has length 2.',
    );
  });

  testWidgets(
    'DropdownButtonFormField enabled: true without onChanged updates FormFieldState.value',
    (WidgetTester tester) async {
      final fieldKey = GlobalKey<FormFieldState<int>>();
      await tester.pumpWidget(
        MaterialApp(
          home: Material(
            child: DropdownButtonFormField<int>(
              key: fieldKey,
              initialValue: 1,
              items: const <DropdownMenuItem<int>>[
                DropdownMenuItem<int>(value: 1, child: Text('one')),
                DropdownMenuItem<int>(value: 2, child: Text('two')),
              ],
              enabled: true,
            ),
          ),
        ),
      );

      // Open the menu,
      await tester.tap(find.text('one'));
      await tester.pumpAndSettle();

      // Select the second item,
      await tester.tap(find.text('two').last);
      await tester.pumpAndSettle();

      // Menu should be closed and value updated.
      expect(fieldKey.currentState!.value, 2);
      expect(find.text('two'), findsOneWidget);
    },
  );

  testWidgets('DropdownButtonFormField uses form field state', (WidgetTester tester) async {
    final Key buttonKey = UniqueKey();
    final formKey = GlobalKey<FormState>();
    String? value;
    await tester.pumpWidget(
      StatefulBuilder(
        builder: (BuildContext context, StateSetter setState) {
          return MaterialApp(
            home: Material(
              child: Form(
                key: formKey,
                child: DropdownButtonFormField<String>(
                  key: buttonKey,
                  initialValue: value,
                  hint: const Text('Select Value'),
                  decoration: const InputDecoration(prefixIcon: Icon(Icons.fastfood)),
                  items: menuItems.map((String val) {
                    return DropdownMenuItem<String>(value: val, child: Text(val));
                  }).toList(),
                  validator: (String? v) => v == null ? 'Must select value' : null,
                  onChanged: (String? newValue) {},
                  onSaved: (String? v) {
                    setState(() {
                      value = v;
                    });
                  },
                ),
              ),
            ),
          );
        },
      ),
    );
    int getIndex() {
      final stack = tester.element(find.byType(IndexedStack)).widget as IndexedStack;
      return stack.index!;
    }

    // Initial value of null displays hint
    expect(value, equals(null));
    expect(getIndex(), 4);
    await tester.tap(find.text('Select Value', skipOffstage: false), warnIfMissed: false);
    await tester.pumpAndSettle();
    await tester.tap(find.text('three').last);
    await tester.pumpAndSettle();
    expect(getIndex(), 2);
    // Changes only made to FormField state until form saved
    expect(value, equals(null));
    final FormState form = formKey.currentState!;
    form.save();
    expect(value, equals('three'));
  });

  testWidgets('BorderRadius property works properly for DropdownButtonFormField', (
    WidgetTester tester,
  ) async {
    const radius = 20.0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: DropdownButtonFormField<String>(
              borderRadius: const BorderRadius.all(Radius.circular(radius)),
              initialValue: 'One',
              items: <String>['One', 'Two', 'Three', 'Four'].map<DropdownMenuItem<String>>((
                String value,
              ) {
                return DropdownMenuItem<String>(value: value, child: Text(value));
              }).toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('One'));
    await tester.pumpAndSettle();

    expect(
      find.ancestor(of: find.text('One').last, matching: find.byType(CustomPaint)).at(2),
      paints
        ..save()
        ..rrect()
        ..rrect()
        ..rrect()
        ..rrect(rrect: const RRect.fromLTRBXY(0.0, 0.0, 800.0, 208.0, radius, radius)),
    );
  });

  testWidgets('BorderRadius property clips DropdownButtonFormField', (WidgetTester tester) async {
    const radius = 20.0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: DropdownButtonFormField<String>(
              borderRadius: const BorderRadius.all(Radius.circular(radius)),
              initialValue: 'One',
              items: <String>['One', 'Two', 'Three', 'Four'].map<DropdownMenuItem<String>>((
                String value,
              ) {
                return DropdownMenuItem<String>(value: value, child: Text(value));
              }).toList(),
              onChanged: onChanged,
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('One'));
    await tester.pumpAndSettle();

    final RenderClipRRect renderClip = tester.allRenderObjects.whereType<RenderClipRRect>().first;
    expect(renderClip.borderRadius, const BorderRadius.all(Radius.circular(radius)));
  });

  testWidgets(
    'DropdownButtonFormField deprecated "value" parameter can still be used to set the initial value',
    (WidgetTester tester) async {
      final fieldKey = GlobalKey<FormFieldState<String>>();
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return MaterialApp(
              home: Material(
                child: DropdownButtonFormField<String>(
                  key: fieldKey,
                  value: 'one',
                  hint: const Text('Select Value'),
                  items: menuItems.map((String val) {
                    return DropdownMenuItem<String>(value: val, child: Text(val));
                  }).toList(),
                  onChanged: onChanged,
                ),
              ),
            );
          },
        ),
      );
      expect(fieldKey.currentState!.value, 'one');
    },
  );

  testWidgets(
    'DropdownButtonFormField only uses initialValue parameter when first built and when reset',
    (WidgetTester tester) async {
      final fieldKey = GlobalKey<FormFieldState<String>>();
      await tester.pumpWidget(
        StatefulBuilder(
          builder: (BuildContext context, StateSetter setState) {
            return MaterialApp(
              home: Material(
                child: DropdownButtonFormField<String>(
                  key: fieldKey,
                  initialValue: 'one',
                  hint: const Text('Select Value'),
                  items: menuItems.map((String val) {
                    return DropdownMenuItem<String>(value: val, child: Text(val));
                  }).toList(),
                  onChanged: (String? newValue) {
                    setState(() {
                      // Do nothing, just to trigger a rebuild.
                    });
                  },
                ),
              ),
            );
          },
        ),
      );
      expect(fieldKey.currentState!.value, 'one');

      // Open the dropdown menu.
      await tester.tap(find.text('one'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('three').last);
      await tester.pumpAndSettle();

      // The value should update to selected, not the initial value.
      expect(find.text('three'), findsOneWidget);
      expect(fieldKey.currentState!.value, 'three');

      fieldKey.currentState!.reset();
      await tester.pump();

      // Reset to the initial value.
      expect(find.text('one'), findsOneWidget);
      expect(fieldKey.currentState!.value, 'one');
    },
  );

  testWidgets('DropdownButtonFormField enabled: false with onChanged does not open menu', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: DropdownButtonFormField<int>(
            initialValue: 1,
            items: const <DropdownMenuItem<int>>[
              DropdownMenuItem<int>(value: 1, child: Text('one')),
              DropdownMenuItem<int>(value: 2, child: Text('two')),
            ],
            enabled: false,
            onChanged: (int? v) {},
          ),
        ),
      ),
    );

    // Attempt to open the menu.
    await tester.tap(find.text('one'));
    await tester.pumpAndSettle();

    // Menu should not open, so 'two' should not be visible.
    expect(find.text('two'), findsNothing);
  });

  // Regression test for https://github.com/flutter/flutter/issues/195192.
  testWidgets('DropdownButtonFormField decoration is disabled when the field is disabled', (
    WidgetTester tester,
  ) async {
    Widget buildFormField({bool? enabled, ValueChanged<int?>? onChanged}) {
      return MaterialApp(
        home: Material(
          child: DropdownButtonFormField<int>(
            initialValue: 1,
            items: const <DropdownMenuItem<int>>[
              DropdownMenuItem<int>(value: 1, child: Text('one')),
              DropdownMenuItem<int>(value: 2, child: Text('two')),
            ],
            enabled: enabled,
            onChanged: onChanged,
          ),
        ),
      );
    }

    bool isDecorationEnabled() =>
        tester.widget<InputDecorator>(find.byType(InputDecorator)).decoration.enabled;

    await tester.pumpWidget(buildFormField(onChanged: (int? value) {}));
    expect(isDecorationEnabled(), isTrue);

    await tester.pumpWidget(buildFormField(enabled: false, onChanged: (int? value) {}));
    expect(isDecorationEnabled(), isFalse);

    // Without `enabled`, a null onChanged disables the field.
    await tester.pumpWidget(buildFormField());
    expect(isDecorationEnabled(), isFalse);
  });

  testWidgets('DropdownButtonFormField with onChanged: null still autovalidates', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: DropdownButtonFormField<int>(
            initialValue: 1,
            items: const <DropdownMenuItem<int>>[
              DropdownMenuItem<int>(value: 1, child: Text('one')),
              DropdownMenuItem<int>(value: 2, child: Text('two')),
            ],
            autovalidateMode: AutovalidateMode.always,
            validator: (int? value) => 'error text',
          ),
        ),
      ),
    );

    expect(find.text('error text'), findsOneWidget);
  });

  testWidgets('DropdownButtonFormField underline is at the bottom of the expanded height', (
    WidgetTester tester,
  ) async {
    const containerHeight = 200.0;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: containerHeight,
            child: DropdownButtonFormField<int>(
              isExpanded: true,
              isVerticallyExpanded: true,
              items: const [DropdownMenuItem(value: 1, child: Text('Option 1'))],
              onChanged: (_) {},
            ),
          ),
        ),
      ),
    );

    final Finder decorator = find.byType(InputDecorator);

    final RenderBox box = tester.renderObject(decorator);
    final double width = box.size.width;

    expect(
      decorator,
      paints..line(
        p1: const Offset(0, containerHeight - 0.5),
        p2: Offset(width, containerHeight - 0.5),
      ),
    );
  });

  testWidgets('DropdownButtonFormField selected item color test', (WidgetTester tester) async {
    Widget build({
      ValueChanged<String?>? onChanged,
      String? value,
      Widget? hint,
      Widget? disabledHint,
    }) {
      return MaterialApp(
        theme: ThemeData(disabledColor: Colors.pink),
        home: Scaffold(
          body: Center(
            child: Column(
              children: <Widget>[
                DropdownButtonFormField<String>(
                  style: const TextStyle(color: Colors.yellow),
                  disabledHint: disabledHint,
                  hint: hint,
                  items: const <DropdownMenuItem<String>>[
                    DropdownMenuItem<String>(value: 'one', child: Text('one')),
                    DropdownMenuItem<String>(value: 'two', child: Text('two')),
                  ],
                  initialValue: value,
                  onChanged: onChanged,
                ),
              ],
            ),
          ),
        ),
      );
    }

    Color textColor(String text) {
      return tester.renderObject<RenderParagraph>(find.text(text)).text.style!.color!;
    }

    // The selected value should be displayed when the button is enabled.
    await tester.pumpWidget(build(onChanged: onChanged, value: 'two'));
    // The dropdown icon and the selected menu item are vertically aligned.
    expect(tester.getCenter(find.text('two')).dy, tester.getCenter(find.byType(Icon)).dy);
    // Selected item has a normal color from [DropdownButtonFormField.style]
    // when the button is enabled.
    expect(textColor('two'), Colors.yellow);

    // The selected value should be displayed when the button is disabled.
    await tester.pumpWidget(build(value: 'two'));
    expect(tester.getCenter(find.text('two')).dy, tester.getCenter(find.byType(Icon)).dy);
    // Selected item has a disabled color from [theme.disabledColor]
    // when the button is disable.
    expect(textColor('two'), Colors.pink);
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

  testWidgets('DropdownButtonFormField can inherit from local InputDecorationThemeData', (
    WidgetTester tester,
  ) async {
    const labelText = 'Label';
    const Color labelColor = Colors.green;
    const decoration = InputDecoration(labelText: labelText);
    const decorationTheme = InputDecorationThemeData(labelStyle: TextStyle(color: labelColor));

    await tester.pumpWidget(
      buildFrame(
        localInputDecorationTheme: decorationTheme,
        child: buildDropdownButtonFormField(decoration: decoration),
      ),
    );

    final TextStyle labelStyle = DefaultTextStyle.of(tester.firstElement(find.text(labelText)))
        .style;
    expect(labelStyle.color, labelColor);
  });

  testWidgets('DropdownButtonFormField does not crash at zero area', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox.shrink(
              child: DropdownButtonFormField<String>(
                value: 'a',
                onChanged: onChanged,
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem<String>(value: 'a', child: Text('a')),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(DropdownButtonFormField<String>)), Size.zero);
  });

  // Regression test for https://github.com/flutter/flutter/issues/151460.
  testWidgets('DropdownButtonFormField has hover color', (WidgetTester tester) async {
    tester.binding.focusManager.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    final buttonKey = UniqueKey();

    await tester.pumpWidget(
      buildFrame(
        child: buildDropdownButtonFormField(
          buttonKey: buttonKey,
          onChanged: onChanged,
          // Setting InputDecoration.filled to true is required to get overlay showing.
          decoration: const InputDecoration(filled: true),
        ),
      ),
    );
    await tester.pump();

    final TestGesture gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.moveTo(tester.getCenter(find.byKey(buttonKey)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 15)); // Hover animation.

    // Default hover color.
    final ThemeData theme = Theme.of(tester.element(find.byType(InputDecorator)));
    expect(
      findInputDecoratorBorderPainter(),
      paints..rrect(
        style: PaintingStyle.fill,
        color: Color.alphaBlend(theme.hoverColor, theme.colorScheme.surfaceContainerHighest),
      ),
    );

    // Custom hover color.
    const hoverColor = Color(0xAA00FF00);
    await tester.pumpWidget(
      buildFrame(
        child: buildDropdownButtonFormField(
          buttonKey: buttonKey,
          onChanged: onChanged,
          decoration: const InputDecoration(filled: true, hoverColor: hoverColor),
        ),
      ),
    );
    expect(
      findInputDecoratorBorderPainter(),
      paints..rrect(
        style: PaintingStyle.fill,
        color: Color.alphaBlend(hoverColor, theme.colorScheme.surfaceContainerHighest),
      ),
    );
  });

  // Regression test for https://github.com/flutter/flutter/issues/147069.
  testWidgets('DropdownButtonFormField can be hovered', (WidgetTester tester) async {
    tester.binding.focusManager.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    final buttonKey = UniqueKey();

    await tester.pumpWidget(
      buildFrame(
        child: buildDropdownButtonFormField(buttonKey: buttonKey, onChanged: onChanged),
      ),
    );
    await tester.pump();

    // Check inputDecorator.isHovering value because DropdownButtonFormField
    // delegates to the InputDecorator which manages hover overlay.
    InputDecorator inputDecorator = tester.widget(find.byType(InputDecorator));
    expect(inputDecorator.isHovering, false);

    final TestGesture gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.moveTo(tester.getCenter(find.byKey(buttonKey)));
    await tester.pump();

    inputDecorator = tester.widget(find.byType(InputDecorator));
    expect(inputDecorator.isHovering, true);
  });

  // Regression test for https://github.com/flutter/flutter/issues/166642.
  testWidgets('DropdownButtonFormField can replace focusNode properly', (
    WidgetTester tester,
  ) async {
    tester.binding.focusManager.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    final buttonKey = UniqueKey();
    var focusNode = FocusNode(debugLabel: 'DropdownButtonFormField');
    addTearDown(() => focusNode.dispose());

    Widget buildFormField() => buildFrame(
      child: buildDropdownButtonFormField(
        buttonKey: buttonKey,
        onChanged: onChanged,
        focusNode: focusNode,
        decoration: const InputDecoration(filled: true),
        focusColor: const Color(0xFF00FF00),
      ),
    );

    await tester.pumpWidget(buildFormField());
    final Color defaultBorderColor = Theme.of(tester.element(find.byType(InputDecorator)))
        .colorScheme
        .surfaceContainerHighest;
    expect(
      findInputDecoratorBorderPainter(),
      paints..rrect(style: PaintingStyle.fill, color: defaultBorderColor),
    );

    // Replace focusNode and request focus.
    focusNode.dispose();
    focusNode = FocusNode(debugLabel: 'DropdownButtonFormField');
    focusNode.requestFocus();

    await tester.pumpWidget(buildFormField());
    await tester.pump(); // Wait for requestFocus to take effect.
    expect(
      findInputDecoratorBorderPainter(),
      paints..rrect(style: PaintingStyle.fill, color: const Color(0xFF00FF00)),
    );

    // Replace focusNode and request focus.
    focusNode.dispose();
    focusNode = FocusNode(debugLabel: 'DropdownButtonFormField');
    focusNode.requestFocus();

    await tester.pumpWidget(buildFormField());
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pump(); // Wait for unfocus to take effect.
    expect(
      findInputDecoratorBorderPainter(),
      paints..rrect(style: PaintingStyle.fill, color: defaultBorderColor),
    );
  });

  testWidgets('DropdownButtonFormField should properly dispose its internal FocusNode '
      'when replaced by an external FocusNode', (WidgetTester tester) async {
    final buttonKey = UniqueKey();
    FocusNode? focusNode;
    addTearDown(() => focusNode?.dispose());

    Widget buildFormField() => buildFrame(
      child: buildDropdownButtonFormField(
        buttonKey: buttonKey,
        onChanged: onChanged,
        focusNode: focusNode,
      ),
    );

    await tester.pumpWidget(buildFormField());
    final FocusNode internalNode = tester
        .widget<Focus>(
          find
              .descendant(of: find.byType(DropdownButton<String>), matching: find.byType(Focus))
              .first,
        )
        .focusNode!;

    // Replace internal FocusNode with external FocusNode.
    focusNode = FocusNode(debugLabel: 'DropdownButtonFormField');
    await tester.pumpWidget(buildFormField());

    expect(
      internalNode.dispose,
      throwsA(
        isA<FlutterError>().having(
          (FlutterError error) => error.message,
          'message',
          startsWith('A FocusNode was used after being disposed.'),
        ),
      ),
    );
  });

  testWidgets(
    'DropdownButtonFormField enabled: true without onChanged updates FormFieldState.value',
    (WidgetTester tester) async {
      final fieldKey = GlobalKey<FormFieldState<int>>();
      await tester.pumpWidget(
        MaterialApp(
          home: Material(
            child: DropdownButtonFormField<int>(
              key: fieldKey,
              initialValue: 1,
              items: const <DropdownMenuItem<int>>[
                DropdownMenuItem<int>(value: 1, child: Text('one')),
                DropdownMenuItem<int>(value: 2, child: Text('two')),
              ],
              enabled: true,
            ),
          ),
        ),
      );

      // Open the menu,
      await tester.tap(find.text('one'));
      await tester.pumpAndSettle();

      // Select the second item,
      await tester.tap(find.text('two').last);
      await tester.pumpAndSettle();

      // Menu should be closed and value updated.
      expect(fieldKey.currentState!.value, 2);
      expect(find.text('two'), findsOneWidget);
    },
  );

  testWidgets('DropdownButtonFormField enabled: false with onChanged does not open menu', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: DropdownButtonFormField<int>(
            initialValue: 1,
            items: const <DropdownMenuItem<int>>[
              DropdownMenuItem<int>(value: 1, child: Text('one')),
              DropdownMenuItem<int>(value: 2, child: Text('two')),
            ],
            enabled: false,
            onChanged: (int? v) {},
          ),
        ),
      ),
    );

    // Attempt to open the menu.
    await tester.tap(find.text('one'));
    await tester.pumpAndSettle();

    // Menu should not open, so 'two' should not be visible.
    expect(find.text('two'), findsNothing);
  });

  testWidgets('DropdownButtonFormField with onChanged: null still autovalidates', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: DropdownButtonFormField<int>(
            initialValue: 1,
            items: const <DropdownMenuItem<int>>[
              DropdownMenuItem<int>(value: 1, child: Text('one')),
              DropdownMenuItem<int>(value: 2, child: Text('two')),
            ],
            autovalidateMode: AutovalidateMode.always,
            validator: (int? value) => 'error text',
          ),
        ),
      ),
    );

    expect(find.text('error text'), findsOneWidget);
  });

  group('DropdownButtonFormField decoration hintText', () {
    const decorationHintText = 'Decoration Hint text';
    const hintText = 'Hint text';
    const disabledHintText = 'Disabled Hint text';

    testWidgets('is the fallback value for DropdownButtonFormField.hint', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        buildFrame(
          child: buildDropdownButtonFormField(
            decoration: const InputDecoration(hintText: decorationHintText),
          ),
        ),
      );

      expect(find.text(decorationHintText, skipOffstage: false), findsOne);
    });

    testWidgets('does not override DropdownButtonFormField.hint', (WidgetTester tester) async {
      await tester.pumpWidget(
        buildFrame(
          child: buildDropdownButtonFormField(
            hint: const Text(hintText),
            decoration: const InputDecoration(hintText: decorationHintText),
          ),
        ),
      );

      expect(find.text(hintText, skipOffstage: false), findsOne);
      expect(find.text(decorationHintText, skipOffstage: false), findsNothing);
    });

    testWidgets('is the fallback value for DropdownButtonFormField.disabledHint', (
      WidgetTester tester,
    ) async {
      // The Dropdown is disabled because onChanged is not defined.
      await tester.pumpWidget(
        buildFrame(
          child: buildDropdownButtonFormField(
            decoration: const InputDecoration(hintText: decorationHintText),
          ),
        ),
      );

      expect(find.text(decorationHintText, skipOffstage: false), findsOne);
    });

    testWidgets('does not override DropdownButtonFormField.disabledHint', (
      WidgetTester tester,
    ) async {
      // The Dropdown is disabled because onChanged is not defined.
      await tester.pumpWidget(
        buildFrame(
          child: buildDropdownButtonFormField(
            disabledHint: const Text(disabledHintText),
            decoration: const InputDecoration(hintText: decorationHintText),
          ),
        ),
      );

      expect(find.text(disabledHintText, skipOffstage: false), findsOne);
      expect(find.text(decorationHintText, skipOffstage: false), findsNothing);
    });

    testWidgets('is not used for disabledHint if DropdownButtonFormField.hint is provided', (
      WidgetTester tester,
    ) async {
      // The Dropdown is disabled because onChanged is not defined.
      await tester.pumpWidget(
        buildFrame(
          child: buildDropdownButtonFormField(
            hint: const Text(hintText),
            decoration: const InputDecoration(hintText: decorationHintText),
          ),
        ),
      );

      expect(find.text(hintText, skipOffstage: false), findsOne);
      expect(find.text(decorationHintText, skipOffstage: false), findsNothing);
    });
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
