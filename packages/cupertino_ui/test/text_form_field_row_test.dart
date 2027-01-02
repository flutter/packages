// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'editable_text_utils.dart';

void main() {
  testWidgets('Passes textAlign to underlying CupertinoTextField', (WidgetTester tester) async {
    const TextAlign alignment = TextAlign.center;

    await tester.pumpWidget(
      CupertinoApp(
        home: Center(child: CupertinoTextFormFieldRow(textAlign: alignment)),
      ),
    );

    final Finder textFieldFinder = find.byType(CupertinoTextField);
    expect(textFieldFinder, findsOneWidget);

    final CupertinoTextField textFieldWidget = tester.widget(textFieldFinder);
    expect(textFieldWidget.textAlign, alignment);
  });

  testWidgets('Passes spellCheckConfiguration to underlying CupertinoTextField', (
    WidgetTester tester,
  ) async {
    final spellCheckConfig = SpellCheckConfiguration(
      spellCheckService: DefaultSpellCheckService(),
      misspelledSelectionColor: const Color.fromARGB(255, 255, 255, 0),
    );

    await tester.pumpWidget(
      CupertinoApp(
        home: Center(child: CupertinoTextFormFieldRow(spellCheckConfiguration: spellCheckConfig)),
      ),
    );

    final Finder textFieldFinder = find.byType(CupertinoTextField);
    expect(textFieldFinder, findsOneWidget);

    final CupertinoTextField textFieldWidget = tester.widget(textFieldFinder);
    expect(textFieldWidget.spellCheckConfiguration, spellCheckConfig);
  });

  testWidgets('Passes scrollPhysics to underlying TextField', (WidgetTester tester) async {
    const scrollPhysics = ScrollPhysics();

    await tester.pumpWidget(
      CupertinoApp(
        home: Center(child: CupertinoTextFormFieldRow(scrollPhysics: scrollPhysics)),
      ),
    );

    final Finder textFieldFinder = find.byType(CupertinoTextField);
    expect(textFieldFinder, findsOneWidget);

    final CupertinoTextField textFieldWidget = tester.widget(textFieldFinder);
    expect(textFieldWidget.scrollPhysics, scrollPhysics);
  });

  testWidgets('Passes textAlignVertical to underlying CupertinoTextField', (
    WidgetTester tester,
  ) async {
    const TextAlignVertical textAlignVertical = TextAlignVertical.bottom;

    await tester.pumpWidget(
      CupertinoApp(
        home: Center(child: CupertinoTextFormFieldRow(textAlignVertical: textAlignVertical)),
      ),
    );

    final Finder textFieldFinder = find.byType(CupertinoTextField);
    expect(textFieldFinder, findsOneWidget);

    final CupertinoTextField textFieldWidget = tester.widget(textFieldFinder);
    expect(textFieldWidget.textAlignVertical, textAlignVertical);
  });

  testWidgets('Passes textInputAction to underlying CupertinoTextField', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(child: CupertinoTextFormFieldRow(textInputAction: TextInputAction.next)),
      ),
    );

    final Finder textFieldFinder = find.byType(CupertinoTextField);
    expect(textFieldFinder, findsOneWidget);

    final CupertinoTextField textFieldWidget = tester.widget(textFieldFinder);
    expect(textFieldWidget.textInputAction, TextInputAction.next);
  });

  testWidgets('Passes onEditingComplete to underlying CupertinoTextField', (
    WidgetTester tester,
  ) async {
    void onEditingComplete() {}

    await tester.pumpWidget(
      CupertinoApp(
        home: Center(child: CupertinoTextFormFieldRow(onEditingComplete: onEditingComplete)),
      ),
    );

    final Finder textFieldFinder = find.byType(CupertinoTextField);
    expect(textFieldFinder, findsOneWidget);

    final CupertinoTextField textFieldWidget = tester.widget(textFieldFinder);
    expect(textFieldWidget.onEditingComplete, onEditingComplete);
  });

  testWidgets('Passes cursor attributes to underlying CupertinoTextField', (
    WidgetTester tester,
  ) async {
    const cursorWidth = 3.14;
    const cursorHeight = 6.28;
    const cursorRadius = Radius.circular(4);
    const Color cursorColor = CupertinoColors.systemPurple;

    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoTextFormFieldRow(
            cursorWidth: cursorWidth,
            cursorHeight: cursorHeight,
            cursorRadius: cursorRadius,
            cursorOpacityAnimates: false,
            cursorColor: cursorColor,
          ),
        ),
      ),
    );

    final Finder textFieldFinder = find.byType(CupertinoTextField);
    expect(textFieldFinder, findsOneWidget);

    final CupertinoTextField textFieldWidget = tester.widget(textFieldFinder);
    expect(textFieldWidget.cursorWidth, cursorWidth);
    expect(textFieldWidget.cursorHeight, cursorHeight);
    expect(textFieldWidget.cursorRadius, cursorRadius);
    expect(textFieldWidget.cursorOpacityAnimates, isFalse);
    expect(textFieldWidget.cursorColor, cursorColor);
  });

  testWidgets('Uses the borderless text field defaults when options are omitted', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(CupertinoApp(home: CupertinoTextFormFieldRow()));

    const defaults = CupertinoTextField.borderless();
    final CupertinoTextField field = tester.widget(find.byType(CupertinoTextField));
    expect(field.groupId, defaults.groupId);
    expect(field.onTapOutside, isNull);
    expect(field.suffixMode, defaults.suffixMode);
    expect(field.crossAxisAlignment, defaults.crossAxisAlignment);
    expect(field.clearButtonMode, defaults.clearButtonMode);
    expect(field.cursorRadius, defaults.cursorRadius);
    expect(field.cursorOpacityAnimates, defaults.cursorOpacityAnimates);
    expect(field.dragStartBehavior, defaults.dragStartBehavior);
    expect(field.selectAllOnFocus, defaults.selectAllOnFocus);
    expect(field.clipBehavior, defaults.clipBehavior);
    expect(field.stylusHandwritingEnabled, defaults.stylusHandwritingEnabled);
    expect(field.enableIMEPersonalizedLearning, defaults.enableIMEPersonalizedLearning);
    expect(field.enableInlinePrediction, defaults.enableInlinePrediction);
  });

  testWidgets('Shows the suffix after the clear button clears the field', (
    WidgetTester tester,
  ) async {
    const suffix = Text('Empty');
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoTextFormFieldRow(
            initialValue: 'Value',
            suffix: suffix,
            suffixMode: OverlayVisibilityMode.notEditing,
            crossAxisAlignment: CrossAxisAlignment.start,
            clearButtonMode: OverlayVisibilityMode.editing,
            clearButtonSemanticLabel: 'Clear value',
          ),
        ),
      ),
    );

    final CupertinoTextField field = tester.widget(find.byType(CupertinoTextField));
    expect(field.suffix, same(suffix));
    expect(field.suffixMode, OverlayVisibilityMode.notEditing);
    expect(field.crossAxisAlignment, CrossAxisAlignment.start);
    expect(field.clearButtonMode, OverlayVisibilityMode.editing);
    expect(field.clearButtonSemanticLabel, 'Clear value');
    expect(find.byWidget(suffix), findsNothing);

    await tester.tap(find.bySemanticsLabel('Clear value'));
    await tester.pump();
    final FormFieldState<String> state = tester.state(find.byType(CupertinoTextFormFieldRow));
    expect(state.value, isEmpty);
    expect(find.byWidget(suffix), findsOneWidget);
    expect(find.bySemanticsLabel('Clear value'), findsNothing);
  });

  testWidgets('Passes controllers and interaction options to CupertinoTextField', (
    WidgetTester tester,
  ) async {
    final undoController = UndoHistoryController();
    final scrollController = ScrollController();
    addTearDown(undoController.dispose);
    addTearDown(scrollController.dispose);

    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoTextFormFieldRow(
          undoController: undoController,
          scrollController: scrollController,
          dragStartBehavior: DragStartBehavior.down,
          selectAllOnFocus: true,
          clipBehavior: Clip.none,
          magnifierConfiguration: TextMagnifierConfiguration.disabled,
        ),
      ),
    );

    final CupertinoTextField field = tester.widget(find.byType(CupertinoTextField));
    expect(field.undoController, same(undoController));
    expect(field.scrollController, same(scrollController));
    expect(field.dragStartBehavior, DragStartBehavior.down);
    expect(field.selectAllOnFocus, isTrue);
    expect(field.clipBehavior, Clip.none);
    expect(field.magnifierConfiguration, TextMagnifierConfiguration.disabled);
  });

  testWidgets('onTapOutside distinguishes taps inside and outside the field group', (
    WidgetTester tester,
  ) async {
    final groupId = Object();
    final events = <PointerEvent>[];
    final TapRegionCallback onTapOutside = events.add;
    await tester.pumpWidget(
      CupertinoApp(
        home: Column(
          children: <Widget>[
            CupertinoTextFormFieldRow(
              autofocus: true,
              groupId: groupId,
              onTapOutside: onTapOutside,
            ),
            TextFieldTapRegion(groupId: groupId, child: const Text('Inside')),
            const Text('Outside'),
          ],
        ),
      ),
    );
    await tester.pump(); // Apply autofocus.

    final CupertinoTextField field = tester.widget(find.byType(CupertinoTextField));
    expect(field.groupId, same(groupId));
    expect(field.onTapOutside, onTapOutside);
    await tester.tap(find.text('Inside'));
    expect(events, isEmpty);
    final TestGesture gesture = await tester.startGesture(tester.getCenter(find.text('Outside')));
    expect(events, <Matcher>[isA<PointerDownEvent>()]);
    await gesture.up();
    expect(events, hasLength(1));
  });

  testWidgets('Passes input options to CupertinoTextField', (WidgetTester tester) async {
    final configuration = ContentInsertionConfiguration(
      onContentInserted: (KeyboardInsertedContent content) {},
    );
    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoTextFormFieldRow(
          maxLength: 10,
          maxLengthEnforcement: MaxLengthEnforcement.none,
          contentInsertionConfiguration: configuration,
          stylusHandwritingEnabled: false,
          enableIMEPersonalizedLearning: false,
          enableInlinePrediction: false,
        ),
      ),
    );

    final CupertinoTextField field = tester.widget(find.byType(CupertinoTextField));
    expect(field.maxLengthEnforcement, MaxLengthEnforcement.none);
    expect(field.contentInsertionConfiguration, same(configuration));
    expect(field.stylusHandwritingEnabled, isFalse);
    expect(field.enableIMEPersonalizedLearning, isFalse);
    expect(field.enableInlinePrediction, isFalse);
  });

  testWidgets('onFieldSubmit callbacks are called', (WidgetTester tester) async {
    var called = false;

    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoTextFormFieldRow(
            onFieldSubmitted: (String value) {
              called = true;
            },
          ),
        ),
      ),
    );

    await tester.showKeyboard(find.byType(CupertinoTextField));
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(called, true);
  });

  testWidgets('onChanged callbacks are called', (WidgetTester tester) async {
    late String value;

    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoTextFormFieldRow(
            onChanged: (String v) {
              value = v;
            },
          ),
        ),
      ),
    );

    await tester.enterText(find.byType(CupertinoTextField), 'Soup');
    await tester.pump();
    expect(value, 'Soup');
  });

  testWidgets('autovalidateMode is passed to super', (WidgetTester tester) async {
    var validateCalled = 0;

    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoTextFormFieldRow(
            autovalidateMode: AutovalidateMode.always,
            validator: (String? value) {
              validateCalled++;
              return null;
            },
          ),
        ),
      ),
    );

    expect(validateCalled, 1);
    await tester.enterText(find.byType(CupertinoTextField), 'a');
    await tester.pump();
    expect(validateCalled, 2);
  });

  testWidgets('validate is called if widget is enabled', (WidgetTester tester) async {
    var validateCalled = 0;

    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoTextFormFieldRow(
            enabled: true,
            autovalidateMode: AutovalidateMode.always,
            validator: (String? value) {
              validateCalled += 1;
              return null;
            },
          ),
        ),
      ),
    );

    expect(validateCalled, 1);
    await tester.enterText(find.byType(CupertinoTextField), 'a');
    await tester.pump();
    expect(validateCalled, 2);
  });

  testWidgets('validate is not called if widget is disabled', (WidgetTester tester) async {
    var validateCalled = 0;

    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoTextFormFieldRow(
            enabled: false,
            initialValue: 'ada@',
            autovalidateMode: AutovalidateMode.always,
            validator: (String? value) {
              validateCalled += 1;
              return 'Enter a valid email address';
            },
          ),
        ),
      ),
    );

    expect(validateCalled, 0);
    expect(find.text('Enter a valid email address'), findsNothing);
  });

  testWidgets('readonly text form field will hide cursor by default', (WidgetTester tester) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(child: CupertinoTextFormFieldRow(initialValue: 'readonly', readOnly: true)),
      ),
    );

    await tester.showKeyboard(find.byType(CupertinoTextFormFieldRow));
    expect(tester.testTextInput.hasAnyClients, false);

    await tester.tap(find.byType(CupertinoTextField));
    await tester.pump();
    expect(tester.testTextInput.hasAnyClients, false);

    await tester.longPress(find.text('readonly'));
    await tester.pump();

    // Context menu should not have paste.
    expect(find.byType(CupertinoTextSelectionToolbar), findsOneWidget);
    expect(find.text('Paste'), findsNothing);

    final EditableTextState editableTextState = tester.firstState(find.byType(EditableText));
    final RenderEditable renderEditable = editableTextState.renderEditable;

    // Make sure it does not paint caret for a period of time.
    await tester.pump(const Duration(milliseconds: 200));
    expect(renderEditable, paintsExactlyCountTimes(#drawRect, 0));

    await tester.pump(const Duration(milliseconds: 200));
    expect(renderEditable, paintsExactlyCountTimes(#drawRect, 0));

    await tester.pump(const Duration(milliseconds: 200));
    expect(renderEditable, paintsExactlyCountTimes(#drawRect, 0));
  }, skip: isBrowser); // [intended] We do not use Flutter-rendered context menu on the Web.

  testWidgets('onTap is called upon tap', (WidgetTester tester) async {
    var tapCount = 0;
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoTextFormFieldRow(
            onTap: () {
              tapCount += 1;
            },
          ),
        ),
      ),
    );

    expect(tapCount, 0);
    await tester.tap(find.byType(CupertinoTextField));
    // Wait a bit so they're all single taps and not double taps.
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byType(CupertinoTextField));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byType(CupertinoTextField));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tapCount, 3);
  });

  // Regression test for https://github.com/flutter/flutter/issues/54472.
  testWidgets('reset resets the text fields value to the initialValue', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(child: CupertinoTextFormFieldRow(initialValue: 'initialValue')),
      ),
    );

    await tester.enterText(find.byType(CupertinoTextFormFieldRow), 'changedValue');

    final FormFieldState<String> state = tester.state<FormFieldState<String>>(
      find.byType(CupertinoTextFormFieldRow),
    );
    state.reset();

    expect(find.text('changedValue'), findsNothing);
    expect(find.text('initialValue'), findsOneWidget);
  });

  // Regression test for https://github.com/flutter/flutter/issues/54472.
  testWidgets('didChange changes text fields value', (WidgetTester tester) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(child: CupertinoTextFormFieldRow(initialValue: 'initialValue')),
      ),
    );

    expect(find.text('initialValue'), findsOneWidget);

    final FormFieldState<String> state = tester.state<FormFieldState<String>>(
      find.byType(CupertinoTextFormFieldRow),
    );
    state.didChange('changedValue');

    expect(find.text('initialValue'), findsNothing);
    expect(find.text('changedValue'), findsOneWidget);
  });

  testWidgets('onChanged callbacks value and FormFieldState.value are sync', (
    WidgetTester tester,
  ) async {
    var called = false;

    late FormFieldState<String> state;

    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoTextFormFieldRow(
            onChanged: (String value) {
              called = true;
              expect(value, state.value);
            },
          ),
        ),
      ),
    );

    state = tester.state<FormFieldState<String>>(find.byType(CupertinoTextFormFieldRow));

    await tester.enterText(find.byType(CupertinoTextField), 'Soup');

    expect(called, true);
  });

  testWidgets('autofillHints is passed to super', (WidgetTester tester) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoTextFormFieldRow(
            autofillHints: const <String>[AutofillHints.countryName],
          ),
        ),
      ),
    );

    final CupertinoTextField widget = tester.widget(find.byType(CupertinoTextField));
    expect(widget.autofillHints, equals(const <String>[AutofillHints.countryName]));
  });

  testWidgets('autovalidateMode is passed to super', (WidgetTester tester) async {
    var validateCalled = 0;

    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoPageScaffold(
          child: CupertinoTextFormFieldRow(
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: (String? value) {
              validateCalled++;
              return null;
            },
          ),
        ),
      ),
    );

    expect(validateCalled, 0);
    await tester.enterText(find.byType(CupertinoTextField), 'a');
    await tester.pump();
    expect(validateCalled, 1);
  });

  testWidgets('AutovalidateMode.always mode shows error from the start', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoTextFormFieldRow(
            initialValue: 'Value',
            autovalidateMode: AutovalidateMode.always,
            validator: (String? value) => 'Error',
          ),
        ),
      ),
    );

    final Finder errorTextFinder = find.byType(Text);
    expect(errorTextFinder, findsOneWidget);

    final Text errorText = tester.widget(errorTextFinder);
    expect(errorText.data, 'Error');
  });

  testWidgets('Shows error text upon invalid input', (WidgetTester tester) async {
    final controller = TextEditingController(text: '');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoTextFormFieldRow(
            controller: controller,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            validator: (String? value) => 'Error',
          ),
        ),
      ),
    );

    expect(find.byType(Text), findsNothing);

    controller.text = 'Value';

    await tester.pumpAndSettle();

    final Finder errorTextFinder = find.byType(Text);
    expect(errorTextFinder, findsOneWidget);

    final Text errorText = tester.widget(errorTextFinder);
    expect(errorText.data, 'Error');
  });

  testWidgets('forceErrorText overrides the validator and uses the default error widget', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoTextFormFieldRow(
          forceErrorText: 'Already taken',
          autovalidateMode: AutovalidateMode.always,
          validator: (String? value) => fail('The validator should not run for a forced error.'),
        ),
      ),
    );

    expect(find.text('Already taken'), findsOneWidget);
  });

  testWidgets('Calls errorBuilder only when the field has an error', (WidgetTester tester) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: CupertinoTextFormFieldRow(
          validator: (String? value) => 'Invalid',
          errorBuilder: (BuildContext context, String errorText) => Text('Custom: $errorText'),
        ),
      ),
    );

    expect(tester.widget<CupertinoFormRow>(find.byType(CupertinoFormRow)).error, isNull);
    final FormFieldState<String> state = tester.state(find.byType(CupertinoTextFormFieldRow));
    expect(state.validate(), isFalse);
    await tester.pump();
    expect(find.text('Custom: Invalid'), findsOneWidget);
    expect(find.text('Invalid'), findsNothing);

    state.reset();
    await tester.pump();
    expect(find.text('Custom: Invalid'), findsNothing);
  });

  testWidgets('Shows prefix', (WidgetTester tester) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(child: CupertinoTextFormFieldRow(prefix: const Text('Enter Value'))),
      ),
    );

    final Finder errorTextFinder = find.byType(Text);
    expect(errorTextFinder, findsOneWidget);

    final Text errorText = tester.widget(errorTextFinder);
    expect(errorText.data, 'Enter Value');
  });

  testWidgets('Passes textDirection to underlying CupertinoTextField', (WidgetTester tester) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(child: CupertinoTextFormFieldRow(textDirection: TextDirection.ltr)),
      ),
    );

    final Finder ltrTextFieldFinder = find.byType(CupertinoTextField);
    expect(ltrTextFieldFinder, findsOneWidget);

    final CupertinoTextField ltrTextFieldWidget = tester.widget(ltrTextFieldFinder);
    expect(ltrTextFieldWidget.textDirection, TextDirection.ltr);

    await tester.pumpWidget(
      CupertinoApp(
        home: Center(child: CupertinoTextFormFieldRow(textDirection: TextDirection.rtl)),
      ),
    );

    final Finder rtlTextFieldFinder = find.byType(CupertinoTextField);
    expect(rtlTextFieldFinder, findsOneWidget);

    final CupertinoTextField rtlTextFieldWidget = tester.widget(rtlTextFieldFinder);
    expect(rtlTextFieldWidget.textDirection, TextDirection.rtl);
  });

  testWidgets('CupertinoTextFormFieldRow onChanged is called when the form is reset', (
    WidgetTester tester,
  ) async {
    // Regression test for https://github.com/flutter/flutter/issues/123009.
    final stateKey = GlobalKey<FormFieldState<String>>();
    final formKey = GlobalKey<FormState>();
    var value = 'initialValue';

    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: Form(
            key: formKey,
            child: CupertinoTextFormFieldRow(
              key: stateKey,
              initialValue: value,
              onChanged: (String newValue) {
                value = newValue;
              },
            ),
          ),
        ),
      ),
    );

    // Initial value is 'initialValue'.
    expect(stateKey.currentState!.value, 'initialValue');
    expect(value, 'initialValue');

    // Change value to 'changedValue'.
    await tester.enterText(find.byType(CupertinoTextField), 'changedValue');
    expect(stateKey.currentState!.value, 'changedValue');
    expect(value, 'changedValue');

    // Should be back to 'initialValue' when the form is reset.
    formKey.currentState!.reset();
    await tester.pump();
    expect(stateKey.currentState!.value, 'initialValue');
    expect(value, 'initialValue');
  });

  group('context menu', () {
    testWidgets(
      'iOS uses the system context menu by default if supported',
      (WidgetTester tester) async {
        tester.platformDispatcher.supportsShowingSystemContextMenu = true;
        addTearDown(() {
          tester.platformDispatcher.resetSupportsShowingSystemContextMenu();
          tester.view.reset();
        });

        final controller = TextEditingController(text: 'one two three');
        addTearDown(controller.dispose);
        await tester.pumpWidget(
          // Don't wrap with the global View so that the change to
          // platformDispatcher is read.
          wrapWithView: false,
          View(
            view: tester.view,
            child: CupertinoApp(home: CupertinoTextField(controller: controller)),
          ),
        );

        // No context menu shown.
        expect(find.byType(CupertinoAdaptiveTextSelectionToolbar), findsNothing);
        expect(find.byType(SystemContextMenu), findsNothing);

        // Double tap to select the first word and show the menu.
        await tester.tapAt(textOffsetToPosition(tester, 1));
        await tester.pump(const Duration(milliseconds: 50));
        await tester.tapAt(textOffsetToPosition(tester, 1));
        await tester.pump(SelectionOverlay.fadeDuration);

        expect(find.byType(CupertinoAdaptiveTextSelectionToolbar), findsNothing);
        expect(find.byType(SystemContextMenu), findsOneWidget);
      },
      skip: kIsWeb, // [intended] on web the browser handles the context menu.
      variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    );
  });

  testWidgets(
    'readOnly disallows SystemContextMenu',
    (WidgetTester tester) async {
      // Regression test for https://github.com/flutter/flutter/issues/170521.
      tester.platformDispatcher.supportsShowingSystemContextMenu = true;
      final controller = TextEditingController(text: 'abcdefghijklmnopqr');
      addTearDown(() {
        tester.platformDispatcher.resetSupportsShowingSystemContextMenu();
        tester.view.reset();
        controller.dispose();
      });

      var readOnly = true;
      late StateSetter setState;

      await tester.pumpWidget(
        // Don't wrap with the global View so that the change to
        // platformDispatcher is read.
        wrapWithView: false,
        View(
          view: tester.view,
          child: CupertinoApp(
            home: StatefulBuilder(
              builder: (BuildContext context, StateSetter setter) {
                setState = setter;
                return CupertinoTextFormFieldRow(readOnly: readOnly, controller: controller);
              },
            ),
          ),
        ),
      );

      final Duration waitDuration = SelectionOverlay.fadeDuration > kDoubleTapTimeout
          ? SelectionOverlay.fadeDuration
          : kDoubleTapTimeout;

      // Double tap to select the text.
      await tester.tapAt(textOffsetToPosition(tester, 5));
      await tester.pump(kDoubleTapTimeout ~/ 2);
      await tester.tapAt(textOffsetToPosition(tester, 5));
      await tester.pump(waitDuration);

      // No error as in https://github.com/flutter/flutter/issues/170521.

      // The Flutter-drawn context menu is shown. The SystemContextMenu is not
      // shown because readOnly is true.
      expect(find.byType(CupertinoAdaptiveTextSelectionToolbar), findsOneWidget);
      expect(find.byType(SystemContextMenu), findsNothing);

      // Turn off readOnly and hide the context menu.
      setState(() {
        readOnly = false;
      });
      await tester.tap(find.text('Copy'));
      await tester.pump(waitDuration);

      expect(find.byType(CupertinoAdaptiveTextSelectionToolbar), findsNothing);
      expect(find.byType(SystemContextMenu), findsNothing);

      // Double tap to show the context menu again.
      await tester.tapAt(textOffsetToPosition(tester, 5));
      await tester.pump(kDoubleTapTimeout ~/ 2);
      await tester.tapAt(textOffsetToPosition(tester, 5));
      await tester.pump(waitDuration);

      // Now iOS is showing the SystemContextMenu while others continue to show
      // the Flutter-drawn context menu.
      switch (defaultTargetPlatform) {
        case TargetPlatform.iOS:
          expect(find.byType(SystemContextMenu), findsOneWidget);
        case TargetPlatform.macOS:
        case TargetPlatform.android:
        case TargetPlatform.fuchsia:
        case TargetPlatform.linux:
        case TargetPlatform.windows:
          expect(find.byType(CupertinoAdaptiveTextSelectionToolbar), findsOneWidget);
      }
    },
    variant: TargetPlatformVariant.all(),
    skip: kIsWeb, // [intended] on web the browser handles the context menu.
  );

  testWidgets('CupertinoTextFormFieldRow does not crash at zero area', (WidgetTester tester) async {
    tester.view.physicalSize = Size.zero;
    final controller = TextEditingController(text: 'X');
    addTearDown(tester.view.reset);
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(child: CupertinoTextFormFieldRow(controller: controller)),
      ),
    );
    expect(tester.getSize(find.byType(CupertinoTextFormFieldRow)), Size.zero);
    controller.selection = const TextSelection.collapsed(offset: 0);
    await tester.pump();
  });
}
