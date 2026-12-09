// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'dropdown_button_tester.dart';

// TODO(navaronbracke): move remaining DropdownButton tests into this file

void main() {
  final Type dropdownButtonType = DropdownButton<String>(
    onChanged: (_) {},
    items: const <DropdownMenuItem<String>>[],
  ).runtimeType;

  void onChanged<T>(T _) {}

  Widget buildDropdownWithHint({
    required AlignmentDirectional alignment,
    required bool isExpanded,
    bool enableSelectedItemBuilder = false,
  }) {
    return buildFrame(
      useMaterial3: false,
      mediaSize: const Size(800, 600),
      child: buildDropdownButton(
        hint: const Text('hint'),
        itemHeight: 100.0,
        isExpanded: isExpanded,
        alignment: alignment,
        selectedItemBuilder: enableSelectedItemBuilder
            ? (BuildContext context) {
                return menuItems.map<Widget>((String item) {
                  return ColoredBox(color: const Color(0xFF00FF00), child: Text(item));
                }).toList();
              }
            : null,
      ),
    );
  }

  Future<void> checkDropdownButtonColor(WidgetTester tester, {Color? color}) async {
    const text = 'foo';
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: false),
        home: Material(
          child: DropdownButton<String>(
            dropdownColor: color,
            value: text,
            items: const <DropdownMenuItem<String>>[
              DropdownMenuItem<String>(value: text, child: Text(text)),
            ],
            onChanged: onChanged,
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

  // When the dropdown's menu is popped up, a RenderParagraph for the selected
  // menu's text item will appear both in the dropdown button and in the menu.
  // The RenderParagraphs should be aligned, i.e. they should have the same
  // size and location.
  void checkSelectedItemTextGeometry(WidgetTester tester, String value) {
    final List<RenderBox> boxes = tester
        .renderObjectList<RenderBox>(find.byKey(ValueKey<String>('${value}Text')))
        .toList();
    expect(boxes.length, equals(2));
    final RenderBox box0 = boxes[0];
    final RenderBox box1 = boxes[1];
    expect(box0.localToGlobal(Offset.zero), equals(box1.localToGlobal(Offset.zero)));
    expect(box0.size, equals(box1.size));
  }

  // The dropdown menu isn't readily accessible. To find it we're assuming that it
  // contains a ListView and that it's an instance of _DropdownMenu.
  Rect getMenuRect(WidgetTester tester) {
    late Rect menuRect;
    tester.element(find.byType(ListView)).visitAncestorElements((Element element) {
      if (element.toString().startsWith('_DropdownMenu')) {
        final box = element.findRenderObject()! as RenderBox;
        menuRect = box.localToGlobal(Offset.zero) & box.size;
        return false;
      }
      return true;
    });
    return menuRect;
  }

  Finder findDropdownButtonIconRichText(Key iconKey) {
    return find.descendant(of: find.byKey(iconKey), matching: find.byType(RichText));
  }

  testWidgets('Default DropdownButton golden', (WidgetTester tester) async {
    final Key buttonKey = UniqueKey();
    Widget build() => buildFrame(
      useMaterial3: false,
      child: buildDropdownButton(buttonKey: buttonKey, onChanged: onChanged),
    );
    await tester.pumpWidget(build());
    final Finder buttonFinder = find.byKey(buttonKey);
    assert(tester.renderObject(buttonFinder).attached);
    await expectLater(
      find.ancestor(of: buttonFinder, matching: find.byType(RepaintBoundary)).first,
      matchesGoldenFile('dropdown_test.default.png'),
    );
  });

  testWidgets('Expanded DropdownButton golden', (WidgetTester tester) async {
    final Key buttonKey = UniqueKey();
    Widget build() => buildFrame(
      useMaterial3: false,
      child: buildDropdownButton(buttonKey: buttonKey, isExpanded: true, onChanged: onChanged),
    );
    await tester.pumpWidget(build());
    final Finder buttonFinder = find.byKey(buttonKey);
    assert(tester.renderObject(buttonFinder).attached);
    await expectLater(
      find.ancestor(of: buttonFinder, matching: find.byType(RepaintBoundary)).first,
      matchesGoldenFile('dropdown_test.expanded.png'),
    );
  });

  testWidgets('DropdownButton button control test', (WidgetTester tester) async {
    String? value = 'one';
    void didChangeValue(String? newValue) {
      value = newValue;
    }

    Widget build() => buildFrame(
      child: buildDropdownButton(initialValue: value, onChanged: didChangeValue),
    );

    await tester.pumpWidget(build());

    await tester.tap(find.text('one'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1)); // finish the menu animation

    expect(value, equals('one'));

    await tester.tap(find.text('three').last);

    await tester.pump();
    await tester.pump(const Duration(seconds: 1)); // finish the menu animation

    expect(value, equals('three'));

    await tester.tap(find.text('three', skipOffstage: false), warnIfMissed: false);
    await tester.pump();
    await tester.pump(const Duration(seconds: 1)); // finish the menu animation

    expect(value, equals('three'));

    await tester.pumpWidget(build());

    await tester.tap(find.text('two').last);

    await tester.pump();
    await tester.pump(const Duration(seconds: 1)); // finish the menu animation

    expect(value, equals('two'));
  });

  testWidgets('DropdownButton hint alignment', (WidgetTester tester) async {
    const hintText = 'hint';

    // AlignmentDirectional.centerStart (default)
    await tester.pumpWidget(
      buildDropdownWithHint(alignment: AlignmentDirectional.centerStart, isExpanded: false),
    );
    expect(tester.getTopLeft(find.text(hintText, skipOffstage: false)).dx, 348.0);
    expect(tester.getTopLeft(find.text(hintText, skipOffstage: false)).dy, 292.0);
    // AlignmentDirectional.topStart
    await tester.pumpWidget(
      buildDropdownWithHint(alignment: AlignmentDirectional.topStart, isExpanded: false),
    );
    expect(tester.getTopLeft(find.text(hintText, skipOffstage: false)).dx, 348.0);
    expect(tester.getTopLeft(find.text(hintText, skipOffstage: false)).dy, 250.0);
    // AlignmentDirectional.bottomStart
    await tester.pumpWidget(
      buildDropdownWithHint(alignment: AlignmentDirectional.bottomStart, isExpanded: false),
    );
    expect(tester.getBottomLeft(find.text(hintText, skipOffstage: false)).dx, 348.0);
    expect(tester.getBottomLeft(find.text(hintText, skipOffstage: false)).dy, 350.0);
    // AlignmentDirectional.center
    await tester.pumpWidget(
      buildDropdownWithHint(alignment: AlignmentDirectional.center, isExpanded: false),
    );
    expect(tester.getCenter(find.text(hintText, skipOffstage: false)).dx, 388.0);
    expect(tester.getCenter(find.text(hintText, skipOffstage: false)).dy, 300.0);
    // AlignmentDirectional.topEnd
    await tester.pumpWidget(
      buildDropdownWithHint(alignment: AlignmentDirectional.topEnd, isExpanded: false),
    );
    expect(tester.getTopRight(find.text(hintText, skipOffstage: false)).dx, 428.0);
    expect(tester.getTopRight(find.text(hintText, skipOffstage: false)).dy, 250.0);
    // AlignmentDirectional.centerEnd
    await tester.pumpWidget(
      buildDropdownWithHint(alignment: AlignmentDirectional.centerEnd, isExpanded: false),
    );
    expect(tester.getTopRight(find.text(hintText, skipOffstage: false)).dx, 428.0);
    expect(tester.getTopRight(find.text(hintText, skipOffstage: false)).dy, 292.0);
    // AlignmentDirectional.bottomEnd
    await tester.pumpWidget(
      buildDropdownWithHint(alignment: AlignmentDirectional.bottomEnd, isExpanded: false),
    );
    expect(tester.getTopRight(find.text(hintText, skipOffstage: false)).dx, 428.0);
    expect(tester.getTopRight(find.text(hintText, skipOffstage: false)).dy, 334.0);

    // DropdownButton with `isExpanded: true`
    // AlignmentDirectional.centerStart (default)
    await tester.pumpWidget(
      buildDropdownWithHint(alignment: AlignmentDirectional.centerStart, isExpanded: true),
    );
    expect(tester.getTopLeft(find.text(hintText, skipOffstage: false)).dx, 0.0);
    expect(tester.getTopLeft(find.text(hintText, skipOffstage: false)).dy, 292.0);
    // AlignmentDirectional.topStart
    await tester.pumpWidget(
      buildDropdownWithHint(alignment: AlignmentDirectional.topStart, isExpanded: true),
    );
    expect(tester.getTopLeft(find.text(hintText, skipOffstage: false)).dx, 0.0);
    expect(tester.getTopLeft(find.text(hintText, skipOffstage: false)).dy, 250.0);
    // AlignmentDirectional.bottomStart
    await tester.pumpWidget(
      buildDropdownWithHint(alignment: AlignmentDirectional.bottomStart, isExpanded: true),
    );
    expect(tester.getBottomLeft(find.text(hintText, skipOffstage: false)).dx, 0.0);
    expect(tester.getBottomLeft(find.text(hintText, skipOffstage: false)).dy, 350.0);
    // AlignmentDirectional.center
    await tester.pumpWidget(
      buildDropdownWithHint(alignment: AlignmentDirectional.center, isExpanded: true),
    );
    expect(tester.getCenter(find.text(hintText, skipOffstage: false)).dx, 388.0);
    expect(tester.getCenter(find.text(hintText, skipOffstage: false)).dy, 300.0);
    // AlignmentDirectional.topEnd
    await tester.pumpWidget(
      buildDropdownWithHint(alignment: AlignmentDirectional.topEnd, isExpanded: true),
    );
    expect(tester.getTopRight(find.text(hintText, skipOffstage: false)).dx, 776.0);
    expect(tester.getTopRight(find.text(hintText, skipOffstage: false)).dy, 250.0);
    // AlignmentDirectional.centerEnd
    await tester.pumpWidget(
      buildDropdownWithHint(alignment: AlignmentDirectional.centerEnd, isExpanded: true),
    );
    expect(tester.getTopRight(find.text(hintText, skipOffstage: false)).dx, 776.0);
    expect(tester.getTopRight(find.text(hintText, skipOffstage: false)).dy, 292.0);
    // AlignmentDirectional.bottomEnd
    await tester.pumpWidget(
      buildDropdownWithHint(alignment: AlignmentDirectional.bottomEnd, isExpanded: true),
    );
    expect(tester.getBottomRight(find.text(hintText, skipOffstage: false)).dx, 776.0);
    expect(tester.getBottomRight(find.text(hintText, skipOffstage: false)).dy, 350.0);
  });

  testWidgets('DropdownButton uses default color when expanded', (WidgetTester tester) async {
    await checkDropdownButtonColor(tester);
  });

  testWidgets('DropdownButton uses dropdownColor when expanded', (WidgetTester tester) async {
    await checkDropdownButtonColor(tester, color: const Color.fromRGBO(120, 220, 70, 0.8));
  });

  testWidgets('DropdownButton with isDense:true aligns selected menu item', (
    WidgetTester tester,
  ) async {
    final Key buttonKey = UniqueKey();

    Widget build() => buildFrame(
      child: buildDropdownButton(buttonKey: buttonKey, isDense: true, onChanged: onChanged),
    );

    await tester.pumpWidget(build());
    final RenderBox buttonBox = tester.renderObject<RenderBox>(find.byKey(buttonKey));
    assert(buttonBox.attached);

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
    final double menuItemHeight = itemBoxes
        .map<double>((RenderBox box) => box.size.height)
        .reduce(math.max);
    expect(menuItemHeight, greaterThan(buttonBox.size.height));

    for (final itemBox in itemBoxes) {
      assert(itemBox.attached);
      final Offset buttonBoxCenter = buttonBox.size.center(buttonBox.localToGlobal(Offset.zero));
      final Offset itemBoxCenter = itemBox.size.center(itemBox.localToGlobal(Offset.zero));
      expect(buttonBoxCenter.dy, equals(itemBoxCenter.dy));
    }

    // The two RenderParagraph objects, for the 'two' items' Text children,
    // should have the same size and location.
    checkSelectedItemTextGeometry(tester, 'two');
  });

  testWidgets(
    'DropdownButton should use its own size and color properties over those defined by the theme',
    (WidgetTester tester) async {
      final Key iconKey = UniqueKey();

      final customIcon = Icon(Icons.assessment, key: iconKey, size: 40.0, color: Colors.yellow);

      await tester.pumpWidget(
        buildFrame(
          child: buildDropdownButton(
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
      expect(icon.size, const Size(40.0, 40.0));

      // test for enabled color
      final RichText enabledRichText = tester.widget<RichText>(
        findDropdownButtonIconRichText(iconKey),
      );
      expect(enabledRichText.text.style!.color, Colors.yellow);

      // test for disabled color
      await tester.pumpWidget(
        buildFrame(
          child: buildDropdownButton(
            icon: customIcon,
            iconSize: 30.0,
            iconEnabledColor: Colors.pink,
            iconDisabledColor: Colors.orange,
          ),
        ),
      );

      final RichText disabledRichText = tester.widget<RichText>(
        findDropdownButtonIconRichText(iconKey),
      );
      expect(disabledRichText.text.style!.color, Colors.yellow);
    },
  );

  testWidgets('DropdownButton must fit within the screen', (WidgetTester tester) async {
    // In all of the tests that follow we're assuming that the dropdown menu
    // is horizontally aligned with the center of the dropdown button and padded
    // on the top, left, and right.
    const buttonPadding = EdgeInsets.only(top: 8.0, left: 16.0, right: 24.0);

    Rect getExpandedButtonRect() {
      final RenderBox box = tester.renderObject<RenderBox>(find.byType(dropdownButtonType));
      final Rect buttonRect = box.localToGlobal(Offset.zero) & box.size;
      return buttonPadding.inflateRect(buttonRect);
    }

    late Rect buttonRect;
    late Rect menuRect;

    Future<void> popUpAndDown(Widget frame) async {
      await tester.pumpWidget(frame);
      await tester.tap(find.byType(dropdownButtonType));
      await tester.pumpAndSettle();
      menuRect = getMenuRect(tester);
      buttonRect = getExpandedButtonRect();
      await tester.tap(find.byType(dropdownButtonType, skipOffstage: false), warnIfMissed: false);
    }

    // Dropdown button is along the top of the app. The top of the menu is
    // aligned with the top of the expanded button and shifted horizontally
    // so that it fits within the frame.

    await popUpAndDown(
      buildFrame(
        dropdownAlignment: Alignment.topLeft,
        child: buildDropdownButton(initialValue: menuItems.last, onChanged: onChanged),
      ),
    );
    expect(menuRect.topLeft, Offset.zero);
    expect(menuRect.topRight, Offset(menuRect.width, 0.0));

    await popUpAndDown(
      buildFrame(
        dropdownAlignment: Alignment.topCenter,
        child: buildDropdownButton(initialValue: menuItems.last, onChanged: onChanged),
      ),
    );
    expect(menuRect.topLeft, Offset(buttonRect.left, 0.0));
    expect(menuRect.topRight, Offset(buttonRect.right, 0.0));

    await popUpAndDown(
      buildFrame(
        dropdownAlignment: Alignment.topRight,
        child: buildDropdownButton(initialValue: menuItems.last, onChanged: onChanged),
      ),
    );
    expect(menuRect.topLeft, Offset(800.0 - menuRect.width, 0.0));
    expect(menuRect.topRight, const Offset(800.0, 0.0));

    // Dropdown button is along the middle of the app. The top of the menu is
    // aligned with the top of the expanded button (because the 1st item
    // is selected) and shifted horizontally so that it fits within the frame.

    await popUpAndDown(
      buildFrame(
        dropdownAlignment: Alignment.centerLeft,
        child: buildDropdownButton(initialValue: menuItems.first, onChanged: onChanged),
      ),
    );
    expect(menuRect.topLeft, Offset(0.0, buttonRect.top));
    expect(menuRect.topRight, Offset(menuRect.width, buttonRect.top));

    await popUpAndDown(
      buildFrame(
        child: buildDropdownButton(initialValue: menuItems.first, onChanged: onChanged),
      ),
    );
    expect(menuRect.topLeft, buttonRect.topLeft);
    expect(menuRect.topRight, buttonRect.topRight);

    await popUpAndDown(
      buildFrame(
        dropdownAlignment: Alignment.centerRight,
        child: buildDropdownButton(initialValue: menuItems.first, onChanged: onChanged),
      ),
    );
    expect(menuRect.topLeft, Offset(800.0 - menuRect.width, buttonRect.top));
    expect(menuRect.topRight, Offset(800.0, buttonRect.top));

    // Dropdown button is along the bottom of the app. The bottom of the menu is
    // aligned with the bottom of the expanded button and shifted horizontally
    // so that it fits within the frame.

    await popUpAndDown(
      buildFrame(
        dropdownAlignment: Alignment.bottomLeft,
        child: buildDropdownButton(initialValue: menuItems.first, onChanged: onChanged),
      ),
    );
    expect(menuRect.bottomLeft, const Offset(0.0, 600.0));
    expect(menuRect.bottomRight, Offset(menuRect.width, 600.0));

    await popUpAndDown(
      buildFrame(
        dropdownAlignment: Alignment.bottomCenter,
        child: buildDropdownButton(initialValue: menuItems.first, onChanged: onChanged),
      ),
    );
    expect(menuRect.bottomLeft, Offset(buttonRect.left, 600.0));
    expect(menuRect.bottomRight, Offset(buttonRect.right, 600.0));

    await popUpAndDown(
      buildFrame(
        dropdownAlignment: Alignment.bottomRight,
        child: buildDropdownButton(initialValue: menuItems.first, onChanged: onChanged),
      ),
    );
    expect(menuRect.bottomLeft, Offset(800.0 - menuRect.width, 600.0));
    expect(menuRect.bottomRight, const Offset(800.0, 600.0));
  });

  testWidgets('DropdownButton can be focused, and has focusColor', (WidgetTester tester) async {
    tester.binding.focusManager.highlightStrategy = FocusHighlightStrategy.alwaysTraditional;
    final buttonKey = UniqueKey();
    final focusNode = FocusNode(debugLabel: 'DropdownButton');
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      buildFrame(
        useMaterial3: false,
        child: buildDropdownButton(
          buttonKey: buttonKey,
          onChanged: onChanged,
          focusNode: focusNode,
          autofocus: true,
        ),
      ),
    );
    await tester.pumpAndSettle(); // Pump a frame for autofocus to take effect.
    expect(focusNode.hasPrimaryFocus, isTrue);
    expect(
      find.byType(Material),
      paints..rect(
        rect: const Rect.fromLTRB(348.0, 276.0, 452.0, 324.0),
        color: const Color(0x1F000000),
      ),
    );

    await tester.pumpWidget(
      buildFrame(
        useMaterial3: false,
        child: buildDropdownButton(
          buttonKey: buttonKey,
          onChanged: onChanged,
          focusNode: focusNode,
          focusColor: const Color(0xFF00FF00),
        ),
      ),
    );
    await tester.pumpAndSettle(); // Pump a frame for autofocus to take effect.
    expect(
      find.byType(Material),
      paints..rect(
        rect: const Rect.fromLTRB(348.0, 276.0, 452.0, 324.0),
        color: const Color(0x1F00FF00),
      ),
    );
  });
}
