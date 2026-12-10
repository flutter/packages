// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:a11y_assessments/use_cases/dropdown_menu.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'test_utils.dart';

void main() {
  testWidgets('dropdown menu can run', (WidgetTester tester) async {
    await pumpsUseCase(tester, DropdownMenuUseCase());
    expect(find.byType(DropdownMenu<String>), findsExactly(2));

    // Test the enabled dropdown menu
    {
      final Finder finder = find.byKey(const Key('enabled dropdown menu'));
      await tester.tap(
        find.descendant(of: finder, matching: find.byIcon(Icons.arrow_drop_down)).first,
      );
      await tester.pumpAndSettle();

      expect(find.widgetWithText(MenuItemButton, 'banana'), findsWidgets);
      await tester.tap(find.widgetWithText(MenuItemButton, 'banana').last, warnIfMissed: false);
      await tester.pumpAndSettle();
    }

    // Test the disabled dropdown menu
    {
      final Finder finder = find.byKey(const Key('disabled dropdown menu'));
      final DropdownMenu<String> dropdownMenu = tester.widget<DropdownMenu<String>>(finder);
      expect(dropdownMenu.enabled, isFalse);
    }
  });

  testWidgets('dropdown menu demo page has one h1 tag', (WidgetTester tester) async {
    await pumpsUseCase(tester, DropdownMenuUseCase());
    final Finder findHeadingLevelOnes = find.bySemanticsLabel('DropdownMenu Demo');
    await tester.pumpAndSettle();
    expect(findHeadingLevelOnes, findsOne);
  });

  testWidgets('dropdown menu use case content is not a semantic list', (WidgetTester tester) async {
    await pumpsUseCase(tester, DropdownMenuUseCase());
    expect(hasSemanticsList(tester, find.byType(ListView)), isFalse);
  });

  // Under standard contrast, secondaryContainer against surfaceContainer does
  // not reach a 3:1 contrast ratio. The use case uses medium contrast
  // (contrastLevel: 0.5) and preserves high contrast (contrastLevel: 1.0) when
  // active to satisfy WCAG 2.1 Success Criterion 1.4.11 (Non-text Contrast).
  for (final Brightness brightness in Brightness.values) {
    for (final highContrast in <bool>[false, true]) {
      final contrastLabel = highContrast ? 'high' : 'medium';
      testWidgets('dropdown menu active option has at least 3:1 contrast ratio in '
          '$contrastLabel contrast ${brightness.name} mode', (WidgetTester tester) async {
        await tester.pumpWidget(
          MediaQuery(
            data: MediaQueryData(platformBrightness: brightness, highContrast: highContrast),
            child: MaterialApp(
              theme: ThemeData(brightness: Brightness.light),
              darkTheme: ThemeData(brightness: Brightness.dark),
              home: Builder(
                builder: (BuildContext context) {
                  return DropdownMenuUseCase().buildWithTitle(context);
                },
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final Finder enabledDropdown = find.byKey(const Key('enabled dropdown menu'));
        await tester.tap(
          find.descendant(of: enabledDropdown, matching: find.byIcon(Icons.arrow_drop_down)).first,
        );
        await tester.pumpAndSettle();

        final expectedScheme = ColorScheme.fromSeed(
          brightness: brightness,
          seedColor: const Color(0xff6750a4),
          contrastLevel: highContrast ? 1.0 : 0.5,
        );
        final ColorScheme colorScheme = Theme.of(tester.element(enabledDropdown)).colorScheme;
        expect(colorScheme.brightness, brightness);
        expect(colorScheme.surfaceContainer, expectedScheme.surfaceContainer);
        expect(colorScheme.secondaryContainer, expectedScheme.secondaryContainer);
        expect(colorScheme.onSecondaryContainer, expectedScheme.onSecondaryContainer);

        final Finder menuPanel = find.byWidgetPredicate(
          (Widget w) => '${w.runtimeType}' == '_MenuPanel',
        );
        final Material menuMaterial = tester.widget<Material>(
          find.descendant(of: menuPanel, matching: find.byType(Material)).first,
        );
        expect(menuMaterial.color, colorScheme.surfaceContainer);

        final Finder selectedItem = find.widgetWithText(MenuItemButton, 'apple').last;
        final Material selectedMaterial = tester.widget<Material>(
          find.descendant(of: selectedItem, matching: find.byType(Material)),
        );
        expect(selectedMaterial.color, colorScheme.secondaryContainer);
        expect(selectedMaterial.textStyle?.color, colorScheme.onSecondaryContainer);

        final Color blendedSelectedBg = Color.alphaBlend(
          selectedMaterial.color!,
          menuMaterial.color!,
        );
        final Color blendedSelectedFg = Color.alphaBlend(
          paintedTextColor(tester, find.descendant(of: selectedItem, matching: find.text('apple'))),
          blendedSelectedBg,
        );
        expect(contrastRatio(blendedSelectedBg, menuMaterial.color!), greaterThanOrEqualTo(3.0));
        expect(contrastRatio(blendedSelectedFg, blendedSelectedBg), greaterThanOrEqualTo(4.5));
      });
    }
  }
}
