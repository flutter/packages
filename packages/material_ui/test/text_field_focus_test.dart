// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async' show unawaited;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  // Regression test for https://github.com/flutter/flutter/issues/87099
  testWidgets('TextField.autofocus should skip the element that never layout', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Navigator(
            pages: const <Page<void>>[_APage(), _BPage()],
            onPopPage: (Route<dynamic> route, dynamic result) {
              return false;
            },
          ),
        ),
      ),
    );

    expect(tester.takeException(), isNull);
  });

  testWidgets('Dialog interaction', (WidgetTester tester) async {
    expect(tester.testTextInput.isVisible, isFalse);

    final focusNode = FocusNode(debugLabel: 'Editable Text Node');
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Center(child: TextField(focusNode: focusNode, autofocus: true)),
        ),
      ),
    );

    expect(tester.testTextInput.isVisible, isTrue);
    expect(focusNode.hasPrimaryFocus, isTrue);

    final BuildContext context = tester.element(find.byType(TextField));

    unawaited(
      showDialog<void>(
        context: context,
        builder: (BuildContext context) => const SimpleDialog(title: Text('Dialog')),
      ),
    );

    await tester.pump();

    expect(tester.testTextInput.isVisible, isFalse);

    Navigator.of(tester.element(find.text('Dialog'))).pop();
    await tester.pump();

    expect(focusNode.hasPrimaryFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.pumpWidget(Container());

    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('Request focus shows keyboard', (WidgetTester tester) async {
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Center(child: TextField(focusNode: focusNode)),
        ),
      ),
    );

    expect(tester.testTextInput.isVisible, isFalse);

    FocusScope.of(tester.element(find.byType(TextField))).requestFocus(focusNode);
    await tester.idle();

    expect(tester.testTextInput.isVisible, isTrue);

    await tester.pumpWidget(Container());

    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('Autofocus shows keyboard', (WidgetTester tester) async {
    expect(tester.testTextInput.isVisible, isFalse);

    await tester.pumpWidget(
      const MaterialApp(
        home: Material(child: Center(child: TextField(autofocus: true))),
      ),
    );

    expect(tester.testTextInput.isVisible, isTrue);

    await tester.pumpWidget(Container());

    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('Tap shows keyboard', (WidgetTester tester) async {
    expect(tester.testTextInput.isVisible, isFalse);

    await tester.pumpWidget(
      const MaterialApp(
        home: Material(child: Center(child: TextField())),
      ),
    );

    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(find.byType(TextField));
    await tester.idle();

    expect(tester.testTextInput.isVisible, isTrue);
    // Prevent the gesture recognizer from recognizing the next tap as a
    // double-tap.
    await tester.pump(const Duration(seconds: 1));

    tester.testTextInput.hide();
    final EditableTextState state = tester.state<EditableTextState>(find.byType(EditableText));
    state.connectionClosed();

    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(find.byType(TextField));
    await tester.idle();

    expect(tester.testTextInput.isVisible, isTrue);

    await tester.pumpWidget(Container());

    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('Focus triggers keep-alive', (WidgetTester tester) async {
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: ListView(
            children: <Widget>[
              TextField(focusNode: focusNode),
              Container(height: 1000.0),
            ],
          ),
        ),
      ),
    );

    expect(find.byType(TextField), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);

    FocusScope.of(tester.element(find.byType(TextField))).requestFocus(focusNode);
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.drag(find.byType(TextField), const Offset(0.0, -1000.0));
    await tester.pump();
    expect(find.byType(TextField, skipOffstage: false), findsOneWidget);
    expect(tester.testTextInput.isVisible, isTrue);

    focusNode.unfocus();
    await tester.pump();

    expect(find.byType(TextField), findsNothing);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('Focus keep-alive works with GlobalKey reparenting', (WidgetTester tester) async {
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);

    Widget makeTest(String? prefix) {
      return MaterialApp(
        home: Material(
          child: ListView(
            children: <Widget>[
              TextField(
                focusNode: focusNode,
                decoration: InputDecoration(prefixText: prefix),
              ),
              Container(height: 1000.0),
            ],
          ),
        ),
      );
    }

    await tester.pumpWidget(makeTest(null));
    FocusScope.of(tester.element(find.byType(TextField))).requestFocus(focusNode);
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);
    await tester.drag(find.byType(TextField), const Offset(0.0, -1000.0));
    await tester.pump();
    expect(find.byType(TextField, skipOffstage: false), findsOneWidget);
    await tester.pumpWidget(makeTest('test'));
    await tester.pump(); // in case the AutomaticKeepAlive widget thinks it needs a cleanup frame
    expect(find.byType(TextField, skipOffstage: false), findsOneWidget);
  });

  testWidgets('TextField with decoration:null', (WidgetTester tester) async {
    // Regression test for https://github.com/flutter/flutter/issues/16880

    await tester.pumpWidget(
      const MaterialApp(
        home: Material(child: Center(child: TextField(decoration: null))),
      ),
    );

    expect(tester.testTextInput.isVisible, isFalse);
    await tester.tap(find.byType(TextField));
    await tester.idle();
    expect(tester.testTextInput.isVisible, isTrue);
  });

  testWidgets('Sibling FocusScopes', (WidgetTester tester) async {
    expect(tester.testTextInput.isVisible, isFalse);

    final focusScopeNode0 = FocusScopeNode();
    addTearDown(focusScopeNode0.dispose);
    final focusScopeNode1 = FocusScopeNode();
    addTearDown(focusScopeNode1.dispose);

    final Key textField0 = UniqueKey();
    final Key textField1 = UniqueKey();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                FocusScope(
                  node: focusScopeNode0,
                  child: Builder(builder: (BuildContext context) => TextField(key: textField0)),
                ),
                FocusScope(
                  node: focusScopeNode1,
                  child: Builder(builder: (BuildContext context) => TextField(key: textField1)),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(find.byKey(textField0));
    await tester.idle();
    expect(tester.testTextInput.isVisible, isTrue);

    tester.testTextInput.hide();
    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(find.byKey(textField1));
    await tester.idle();
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.byKey(textField0));
    await tester.idle();
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.byKey(textField1));
    await tester.idle();
    expect(tester.testTextInput.isVisible, isTrue);

    tester.testTextInput.hide();
    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(find.byKey(textField0));
    await tester.idle();
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.pumpWidget(Container());
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets('Sibling Navigators', (WidgetTester tester) async {
    expect(tester.testTextInput.isVisible, isFalse);

    final Key textField0 = UniqueKey();
    final Key textField1 = UniqueKey();

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: Column(
              children: <Widget>[
                Expanded(
                  child: Navigator(
                    onGenerateRoute: (RouteSettings settings) {
                      return MaterialPageRoute<void>(
                        builder: (BuildContext context) {
                          return TextField(key: textField0);
                        },
                        settings: settings,
                      );
                    },
                  ),
                ),
                Expanded(
                  child: Navigator(
                    onGenerateRoute: (RouteSettings settings) {
                      return MaterialPageRoute<void>(
                        builder: (BuildContext context) {
                          return TextField(key: textField1);
                        },
                        settings: settings,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(find.byKey(textField0));
    await tester.idle();
    expect(tester.testTextInput.isVisible, isTrue);

    tester.testTextInput.hide();
    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(find.byKey(textField1));
    await tester.idle();
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.byKey(textField0));
    await tester.idle();
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.byKey(textField1));
    await tester.idle();
    expect(tester.testTextInput.isVisible, isTrue);

    tester.testTextInput.hide();
    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(find.byKey(textField0));
    await tester.idle();
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.pumpWidget(Container());
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgets(
    'A Focused text-field will lose focus when clicking outside of its hitbox with a mouse on desktop',
    (WidgetTester tester) async {
      final focusNodeA = FocusNode();
      addTearDown(focusNodeA.dispose);
      final focusNodeB = FocusNode();
      addTearDown(focusNodeB.dispose);

      final Key key = UniqueKey();

      await tester.pumpWidget(
        MaterialApp(
          home: Material(
            child: ListView(
              children: <Widget>[
                TextField(focusNode: focusNodeA),
                Container(key: key, height: 200),
                TextField(focusNode: focusNodeB),
              ],
            ),
          ),
        ),
      );

      final TestGesture down1 = await tester.startGesture(
        tester.getCenter(find.byType(TextField).first),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await tester.pumpAndSettle();
      await down1.up();
      await down1.removePointer();

      expect(focusNodeA.hasFocus, true);
      expect(focusNodeB.hasFocus, false);

      // Click on the container to not hit either text field.
      final TestGesture down2 = await tester.startGesture(
        tester.getCenter(find.byKey(key)),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await tester.pumpAndSettle();
      await down2.up();
      await down2.removePointer();

      expect(focusNodeA.hasFocus, false);
      expect(focusNodeB.hasFocus, false);

      // Second text field can still gain focus.

      final TestGesture down3 = await tester.startGesture(
        tester.getCenter(find.byType(TextField).last),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      await tester.pumpAndSettle();
      await down3.up();
      await down3.removePointer();

      expect(focusNodeA.hasFocus, false);
      expect(focusNodeB.hasFocus, true);
    },
    variant: TargetPlatformVariant.desktop(),
  );

  testWidgets('A Focused text-field will not lose focus when clicking on its decoration', (
    WidgetTester tester,
  ) async {
    final focusNodeA = FocusNode();
    addTearDown(focusNodeA.dispose);
    final Key iconKey = UniqueKey();

    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: ListView(
            children: <Widget>[
              TextField(
                focusNode: focusNodeA,
                decoration: InputDecoration(icon: Icon(Icons.copy_all, key: iconKey)),
              ),
            ],
          ),
        ),
      ),
    );

    final TestGesture down1 = await tester.startGesture(
      tester.getCenter(find.byType(TextField).first),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    await down1.removePointer();

    expect(focusNodeA.hasFocus, true);

    // Click on the icon which has a different RO than the text field's focus node context
    final TestGesture down2 = await tester.startGesture(
      tester.getCenter(find.byKey(iconKey)),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pump();
    await tester.pumpAndSettle();
    await down2.up();
    await down2.removePointer();

    expect(focusNodeA.hasFocus, true);
  }, variant: TargetPlatformVariant.desktop());

  testWidgets(
    'A Focused text-field will lose focus when clicking outside of its hitbox with a mouse on desktop after tab navigation',
    (WidgetTester tester) async {
      final focusNodeA = FocusNode(debugLabel: 'A');
      addTearDown(focusNodeA.dispose);
      final focusNodeB = FocusNode(debugLabel: 'B');
      addTearDown(focusNodeB.dispose);

      final Key key = UniqueKey();

      await tester.pumpWidget(
        MaterialApp(
          home: Material(
            child: ListView(
              children: <Widget>[
                const TextField(),
                const TextField(),
                TextField(focusNode: focusNodeA),
                Container(key: key, height: 200),
                TextField(focusNode: focusNodeB),
              ],
            ),
          ),
        ),
      );
      // Tab over to the 3rd text field.
      for (var i = 0; i < 3; i += 1) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
      }

      Future<void> click(Finder finder) async {
        final TestGesture gesture = await tester.startGesture(
          tester.getCenter(finder),
          kind: PointerDeviceKind.mouse,
        );
        await gesture.up();
        await gesture.removePointer();
      }

      expect(focusNodeA.hasFocus, true);
      expect(focusNodeB.hasFocus, false);

      // Click on the container to not hit either text field.
      await click(find.byKey(key));
      await tester.pump();

      expect(focusNodeA.hasFocus, false);
      expect(focusNodeB.hasFocus, false);

      // Second text field can still gain focus.

      await click(find.byType(TextField).last);
      await tester.pump();

      expect(focusNodeA.hasFocus, false);
      expect(focusNodeB.hasFocus, true);
    },
    variant: TargetPlatformVariant.desktop(),
  );

  testWidgets(
    'TextField with canRequestFocus: false does not show context menu or select on right click',
    (WidgetTester tester) async {
      for (final readOnly in <bool>[false, true]) {
        final focusNode = FocusNode();
        addTearDown(focusNode.dispose);
        final controller = TextEditingController(text: 'hello world');
        addTearDown(controller.dispose);

        await tester.pumpWidget(
          MaterialApp(
            home: Material(
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                canRequestFocus: false,
                readOnly: readOnly,
              ),
            ),
          ),
        );

        await tester.tapAt(tester.getCenter(find.byType(TextField)), buttons: kSecondaryButton);
        await tester.pumpAndSettle();

        expect(focusNode.hasFocus, isFalse);
        expect(controller.selection, const TextSelection.collapsed(offset: -1));
        expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);
      }
    },
    variant: TargetPlatformVariant.desktop(),
  );

  testWidgets(
    'TextField with canRequestFocus: false does not select text or show handles or toolbar',
    (WidgetTester tester) async {
      final focusNode = FocusNode();
      addTearDown(focusNode.dispose);
      final controller = TextEditingController(text: 'hello world');
      addTearDown(controller.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Material(
            child: TextField(controller: controller, focusNode: focusNode, canRequestFocus: false),
          ),
        ),
      );

      final Offset center = tester.getCenter(find.byType(TextField));

      // Tap.
      await tester.tapAt(center);
      await tester.pumpAndSettle();
      expect(focusNode.hasFocus, isFalse);
      expect(controller.selection, const TextSelection.collapsed(offset: -1));
      expect(tester.widget<EditableText>(find.byType(EditableText)).showSelectionHandles, isFalse);
      expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);

      // Double tap.
      await tester.tapAt(center);
      await tester.pump(const Duration(milliseconds: 50));
      await tester.tapAt(center);
      await tester.pumpAndSettle();
      expect(focusNode.hasFocus, isFalse);
      expect(controller.selection, const TextSelection.collapsed(offset: -1));
      expect(tester.widget<EditableText>(find.byType(EditableText)).showSelectionHandles, isFalse);
      expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);

      // Long press.
      await tester.longPressAt(center);
      await tester.pumpAndSettle();
      expect(focusNode.hasFocus, isFalse);
      expect(controller.selection, const TextSelection.collapsed(offset: -1));
      expect(tester.widget<EditableText>(find.byType(EditableText)).showSelectionHandles, isFalse);
      expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);
    },
    variant: TargetPlatformVariant.all(),
  );

  testWidgets('TextField with canRequestFocus: false can still scroll and fire onTap', (
    WidgetTester tester,
  ) async {
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    final controller = TextEditingController(
      text: List<String>.generate(20, (int i) => 'Line $i').join('\n'),
    );
    addTearDown(controller.dispose);
    final scrollController = ScrollController();
    addTearDown(scrollController.dispose);
    var tapCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Center(
            child: SizedBox(
              height: 100,
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                scrollController: scrollController,
                maxLines: 3,
                canRequestFocus: false,
                onTap: () => tapCount++,
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.byType(TextField));
    await tester.pump(const Duration(seconds: 1));
    expect(tapCount, 1);
    expect(focusNode.hasFocus, isFalse);

    expect(scrollController.offset, 0.0);
    await tester.drag(find.byType(TextField), const Offset(0.0, -100.0));
    await tester.pumpAndSettle();
    expect(scrollController.offset, greaterThan(0.0));
  });

  testWidgets('Changing canRequestFocus from true to false hides selection handles and toolbar', (
    WidgetTester tester,
  ) async {
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    final controller = TextEditingController(text: 'hello world');
    addTearDown(controller.dispose);

    Widget buildField({required bool canRequestFocus}) {
      return MaterialApp(
        home: Material(
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            canRequestFocus: canRequestFocus,
          ),
        ),
      );
    }

    await tester.pumpWidget(buildField(canRequestFocus: true));
    await tester.longPress(find.byType(TextField));
    await tester.pumpAndSettle();

    expect(focusNode.hasFocus, isTrue);
    expect(find.byType(AdaptiveTextSelectionToolbar), findsOneWidget);

    await tester.pumpWidget(buildField(canRequestFocus: false));
    await tester.pumpAndSettle();

    expect(focusNode.hasFocus, isFalse);
    expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);
  }, variant: const TargetPlatformVariant({.android, .iOS}));
}

class _APage extends Page<void> {
  const _APage();

  @override
  Route<void> createRoute(BuildContext context) => PageRouteBuilder<void>(
    settings: this,
    pageBuilder: (_, _, _) => const TextField(autofocus: true),
  );
}

class _BPage extends Page<void> {
  const _BPage();

  @override
  Route<void> createRoute(BuildContext context) =>
      PageRouteBuilder<void>(settings: this, pageBuilder: (_, _, _) => const Text('B'));
}
