// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_ui_examples/floating_action_button/floating_action_button.3.dart'
    as example;

void main() {
  Finder fab(String heroTag) {
    return find.byWidgetPredicate(
      (Widget widget) =>
          widget is FloatingActionButton && widget.heroTag == heroTag,
    );
  }

  Finder material(String heroTag) {
    return find.descendant(of: fab(heroTag), matching: find.byType(Material));
  }

  Finder labeledSwitch(String label) {
    return find.descendant(
      of: find.ancestor(of: find.text(label), matching: find.byType(Row)).first,
      matching: find.byType(Switch),
    );
  }

  const heights = <String, double>{
    'small': 56.0,
    'medium': 80.0,
    'large': 96.0,
  };

  testWidgets('Shows the Material 3 Expressive extended sizes', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const example.ExtendedFloatingActionButtonExampleApp(),
    );

    expect(find.byType(FloatingActionButton), findsNWidgets(3));
    expect(find.byType(RawMaterialButton), findsNothing);
    expect(find.text('Create'), findsNWidgets(3));
    for (final MapEntry<String, double> entry in heights.entries) {
      expect(tester.getSize(material(entry.key)).height, entry.value);
    }
  });

  testWidgets('Each size collapses to a square when Extended is off', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const example.ExtendedFloatingActionButtonExampleApp(),
    );

    await tester.tap(labeledSwitch('Extended'));
    await tester.pumpAndSettle();

    expect(find.text('Create'), findsNothing);
    for (final MapEntry<String, double> entry in heights.entries) {
      expect(tester.getSize(material(entry.key)), Size.square(entry.value));
    }
  });

  testWidgets('The toggle shows the single Material 3 extended size', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const example.ExtendedFloatingActionButtonExampleApp(),
    );

    await tester.tap(find.text('Material 3'));
    await tester.pumpAndSettle();

    expect(find.byType(FloatingActionButton), findsOneWidget);
    expect(
      find.descendant(
        of: fab('baseline'),
        matching: find.byType(RawMaterialButton),
      ),
      findsOneWidget,
    );
    expect(tester.getSize(find.byType(RawMaterialButton)).height, 56.0);
  });
}
