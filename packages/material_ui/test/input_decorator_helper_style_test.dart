// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const String supportingText = 'Supporting information';

Future<TextStyle> renderedHelperStyle(
  WidgetTester tester, {
  required bool useMaterial3,
  required InputDecoration decoration,
  InputDecorationThemeData? decorationTheme,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(useMaterial3: useMaterial3, inputDecorationTheme: decorationTheme),
      home: Scaffold(
        body: InputDecorator(decoration: decoration, child: const Text('Input')),
      ),
    ),
  );
  return tester.renderObject<RenderParagraph>(find.text(supportingText)).text.style!;
}

void main() {
  for (final useMaterial3 in <bool>[false, true]) {
    group('Helper widget style (Material ${useMaterial3 ? 3 : 2})', () {
      testWidgets('inherits the same defaults as helperText', (WidgetTester tester) async {
        final TextStyle fromText = await renderedHelperStyle(
          tester,
          useMaterial3: useMaterial3,
          decoration: const InputDecoration(helperText: supportingText),
        );
        final TextStyle fromWidget = await renderedHelperStyle(
          tester,
          useMaterial3: useMaterial3,
          decoration: const InputDecoration(helper: Text(supportingText)),
        );
        expect(fromWidget.fontSize, fromText.fontSize);
        expect(fromWidget.color, fromText.color);
        expect(fromWidget.fontWeight, fromText.fontWeight);
        expect(fromWidget.letterSpacing, fromText.letterSpacing);
      });

      testWidgets('inherits the decoration theme helper style', (WidgetTester tester) async {
        const style = TextStyle(fontSize: 18, color: Colors.purple);
        final TextStyle rendered = await renderedHelperStyle(
          tester,
          useMaterial3: useMaterial3,
          decorationTheme: const InputDecorationThemeData(helperStyle: style),
          decoration: const InputDecoration(helper: Text(supportingText)),
        );
        expect(rendered.fontSize, style.fontSize);
        expect(rendered.color, style.color);
      });

      testWidgets('passes helperStyle through a composite helper', (WidgetTester tester) async {
        const style = TextStyle(fontSize: 17, color: Colors.orange);
        final TextStyle rendered = await renderedHelperStyle(
          tester,
          useMaterial3: useMaterial3,
          decoration: const InputDecoration(
            helperStyle: style,
            helper: Row(children: <Widget>[Text(supportingText)]),
          ),
        );
        expect(rendered.fontSize, style.fontSize);
        expect(rendered.color, style.color);
      });

      testWidgets('preserves the helper Text explicit style', (WidgetTester tester) async {
        const explicit = TextStyle(fontSize: 21, color: Colors.green);
        final TextStyle rendered = await renderedHelperStyle(
          tester,
          useMaterial3: useMaterial3,
          decoration: const InputDecoration(
            helperStyle: TextStyle(fontSize: 17, color: Colors.orange),
            helper: Text(supportingText, style: explicit),
          ),
        );
        expect(rendered.fontSize, explicit.fontSize);
        expect(rendered.color, explicit.color);
      });
    });
  }
}
