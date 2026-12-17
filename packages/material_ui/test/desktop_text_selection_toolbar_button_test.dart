// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('can press', (WidgetTester tester) async {
    var pressed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: DesktopTextSelectionToolbarButton(
            onPressed: () {
              pressed = true;
            },
            child: const Text('Tap me'),
          ),
        ),
      ),
    );

    expect(pressed, false);

    await tester.tap(find.byType(DesktopTextSelectionToolbarButton));
    expect(pressed, true);
  });

  testWidgets('passing null to onPressed disables the button', (WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: DesktopTextSelectionToolbarButton(onPressed: null, child: Text('Cannot tap me')),
        ),
      ),
    );

    expect(find.byType(TextButton), findsOneWidget);
    final TextButton button = tester.widget(find.byType(TextButton));
    expect(button.enabled, isFalse);
  });

  testWidgets('DesktopTextSelectionToolbarButton does not crash at zero area', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Center(
          child: SizedBox.shrink(
            child: DesktopTextSelectionToolbarButton(onPressed: null, child: Text('X')),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(DesktopTextSelectionToolbarButton)), Size.zero);
  });

  testWidgets(
    'DesktopTextSelectionToolbarButton keeps Material 3 TextButton defaults when text buttons use Material 3 Expressive',
    (WidgetTester tester) async {
      Future<(Size, Color?)> measureButton({required bool expressive}) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(
              platform: TargetPlatform.macOS,
              textButtonTheme: TextButtonThemeData(
                variant: expressive ? StyleVariant.material3Expressive : null,
              ),
            ),
            home: const Scaffold(
              body: Center(
                child: DesktopTextSelectionToolbarButton(onPressed: null, child: Text('Paste')),
              ),
            ),
          ),
        );
        // Let the theme change animation finish.
        await tester.pumpAndSettle();
        final Size size = tester.getSize(find.byType(DesktopTextSelectionToolbarButton));
        final Material material = tester.widget<Material>(
          find.descendant(
            of: find.byType(DesktopTextSelectionToolbarButton),
            matching: find.byType(Material),
          ),
        );
        return (size, material.color);
      }

      final (Size m3Size, Color? m3Color) = await measureButton(expressive: false);
      expect(m3Size.height, lessThan(48.0));
      expect(m3Color, Colors.transparent);
      expect(await measureButton(expressive: true), (m3Size, m3Color));
    },
  );
}
