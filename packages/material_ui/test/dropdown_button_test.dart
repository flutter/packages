// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:math' as math;
import 'dart:ui';

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoScrollbar;
import 'package:flutter/foundation.dart' show debugDefaultTargetPlatformOverride, kIsWeb;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'dropdown_button_tester.dart';
import 'feedback_tester.dart';
import 'semantics_tester.dart';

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
}
