// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_ui_examples/floating_action_button/floating_action_button.2.dart'
    as example;

void main() {
  Finder fab(String heroTag) {
    return find.byWidgetPredicate(
      (Widget widget) =>
          widget is FloatingActionButton && widget.heroTag == heroTag,
    );
  }

  void expectColorStyles(
    WidgetTester tester,
    Map<String, (Color, Color)> expectedColors,
  ) {
    for (final MapEntry<String, (Color, Color)> entry
        in expectedColors.entries) {
      expect(find.text(entry.key), findsOneWidget);
      final FloatingActionButton button = tester.widget<FloatingActionButton>(
        fab(entry.key),
      );
      expect(button.backgroundColor, entry.value.$1, reason: entry.key);
      expect(button.foregroundColor, entry.value.$2, reason: entry.key);
    }
  }

  testWidgets('Shows the six Material 3 Expressive color styles', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const example.FloatingActionButtonExampleApp());
    final ColorScheme colorScheme = Theme.of(
      tester.element(find.byType(FloatingActionButton).first),
    ).colorScheme;

    expect(find.byType(FloatingActionButton), findsNWidgets(6));
    expect(find.byType(RawMaterialButton), findsNothing);

    expectColorStyles(tester, <String, (Color, Color)>{
      'Primary container': (
        colorScheme.primaryContainer,
        colorScheme.onPrimaryContainer,
      ),
      'Secondary container': (
        colorScheme.secondaryContainer,
        colorScheme.onSecondaryContainer,
      ),
      'Tertiary container': (
        colorScheme.tertiaryContainer,
        colorScheme.onTertiaryContainer,
      ),
      'Primary': (colorScheme.primary, colorScheme.onPrimary),
      'Secondary': (colorScheme.secondary, colorScheme.onSecondary),
      'Tertiary': (colorScheme.tertiary, colorScheme.onTertiary),
    });
  });

  testWidgets('Shows the Material 3 color styles', (WidgetTester tester) async {
    await tester.pumpWidget(const example.FloatingActionButtonExampleApp());

    await tester.tap(find.text('Material 3'));
    await tester.pumpAndSettle();
    final ColorScheme colorScheme = Theme.of(
      tester.element(find.byType(FloatingActionButton).first),
    ).colorScheme;

    expect(find.byType(FloatingActionButton), findsNWidgets(3));
    expect(find.byType(RawMaterialButton), findsNWidgets(3));

    expectColorStyles(tester, <String, (Color, Color)>{
      'Surface': (colorScheme.surface, colorScheme.primary),
      'Secondary': (
        colorScheme.secondaryContainer,
        colorScheme.onSecondaryContainer,
      ),
      'Tertiary': (
        colorScheme.tertiaryContainer,
        colorScheme.onTertiaryContainer,
      ),
    });
  });
}
