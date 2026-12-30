// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui/cupertino_ui.dart' as cupertino;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_ui_examples/context_menu/editable_text_toolbar_builder.2.dart'
    as example;

void main() {
  testWidgets(
    'showing and hiding the context menu in TextField with a custom toolbar',
    (WidgetTester tester) async {
      bool disabledWasCalled = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.contextMenu, (
            MethodCall methodCall,
          ) {
            if (methodCall.method == 'disableContextMenu') {
              expect(methodCall.arguments, isNull);
              disabledWasCalled = true;
            }
            return;
          });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.contextMenu, null);
      });

      await tester.pumpWidget(
        const example.EditableTextToolbarBuilderExampleApp(),
      );

      expect(BrowserContextMenu.enabled, !kIsWeb);
      expect(disabledWasCalled, kIsWeb);

      await tester.tap(find.byType(EditableText));
      await tester.pump();

      expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);

      // Long pressing the field shows the custom context menu.
      await tester.longPress(find.byType(EditableText));
      await tester.pumpAndSettle();

      expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);

      // The buttons use the default widgets but with custom labels.
      switch (defaultTargetPlatform) {
        case .iOS:
          expect(
            find.byType(cupertino.CupertinoTextSelectionToolbarButton),
            findsAtLeastNWidgets(1),
          );
        case .android:
        case .fuchsia:
          expect(
            find.byType(TextSelectionToolbarTextButton),
            findsAtLeastNWidgets(1),
          );
        case .linux:
        case .windows:
          expect(
            find.byType(DesktopTextSelectionToolbarButton),
            findsAtLeastNWidgets(1),
          );
        case .macOS:
          expect(
            find.byType(cupertino.CupertinoDesktopTextSelectionToolbarButton),
            findsAtLeastNWidgets(1),
          );
      }
      expect(find.text('Copy'), findsNothing);
      expect(find.text('Cut'), findsNothing);
      expect(find.text('Paste'), findsNothing);
      expect(find.text('Select all'), findsNothing);

      // Tap to dismiss.
      await tester.tapAt(tester.getTopLeft(find.byType(EditableText)));
      await tester.pumpAndSettle();

      expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);
      expect(
        find.byType(cupertino.CupertinoTextSelectionToolbarButton),
        findsNothing,
      );
      expect(find.byType(TextSelectionToolbarTextButton), findsNothing);
      expect(find.byType(DesktopTextSelectionToolbarButton), findsNothing);
      expect(
        find.byType(cupertino.CupertinoDesktopTextSelectionToolbarButton),
        findsNothing,
      );
      expect(find.text('Copy'), findsNothing);
      expect(find.text('Cut'), findsNothing);
      expect(find.text('Paste'), findsNothing);
      expect(find.text('Select all'), findsNothing);
    },
    tags: 'reduced-web-test-set',
  );
}
