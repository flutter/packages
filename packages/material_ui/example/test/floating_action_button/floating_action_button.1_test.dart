// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_ui_examples/floating_action_button/floating_action_button.1.dart'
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

  testWidgets('Shows the Material 3 Expressive floating action button sizes', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const example.FloatingActionButtonExampleApp());

    expect(find.byType(FloatingActionButton), findsNWidgets(3));
    expect(fab('small'), findsNothing);
    expect(find.byType(RawMaterialButton), findsNothing);

    const expressiveSizes = <String, (Size, double)>{
      'regular': (Size(56.0, 56.0), 16.0),
      'medium': (Size(80.0, 80.0), 20.0),
      'large': (Size(96.0, 96.0), 28.0),
    };
    for (final MapEntry<String, (Size, double)> entry
        in expressiveSizes.entries) {
      expect(tester.getSize(material(entry.key)), entry.value.$1);
      expect(
        tester.widget<Material>(material(entry.key)).shape,
        RoundedRectangleBorder(borderRadius: .circular(entry.value.$2)),
      );
    }
  });

  testWidgets('Shows the Material 3 floating action button sizes', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const example.FloatingActionButtonExampleApp());

    await tester.tap(find.text('Material 3'));
    await tester.pumpAndSettle();

    expect(find.byType(FloatingActionButton), findsNWidgets(3));
    expect(fab('medium'), findsNothing);
    expect(find.byType(RawMaterialButton), findsNWidgets(3));

    const material3Sizes = <String, (Size, double)>{
      'small': (Size(40.0, 40.0), 12.0),
      'regular': (Size(56.0, 56.0), 16.0),
      'large': (Size(96.0, 96.0), 28.0),
    };
    for (final MapEntry<String, (Size, double)> entry
        in material3Sizes.entries) {
      expect(tester.getSize(material(entry.key)), entry.value.$1);
      expect(
        tester.widget<Material>(material(entry.key)).shape,
        RoundedRectangleBorder(borderRadius: .circular(entry.value.$2)),
      );
    }
  });
}
