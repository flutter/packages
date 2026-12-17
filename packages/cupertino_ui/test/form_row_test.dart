// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Shows prefix', (WidgetTester tester) async {
    const Widget prefix = Text('Enter Value');

    await tester.pumpWidget(
      const CupertinoApp(
        home: Center(
          child: CupertinoFormRow(prefix: prefix, child: CupertinoTextField()),
        ),
      ),
    );

    expect(prefix, tester.widget(find.byType(Text)));
  });

  testWidgets('Shows child', (WidgetTester tester) async {
    const Widget child = CupertinoTextField();

    await tester.pumpWidget(
      const CupertinoApp(
        home: Center(child: CupertinoFormRow(child: child)),
      ),
    );

    expect(child, tester.widget(find.byType(CupertinoTextField)));
  });

  testWidgets('RTL puts prefix after child', (WidgetTester tester) async {
    const Widget prefix = Text('Enter Value');
    const Widget child = CupertinoTextField();

    await tester.pumpWidget(
      const CupertinoApp(
        home: Center(
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: CupertinoFormRow(prefix: prefix, child: child),
          ),
        ),
      ),
    );

    expect(
      tester.getTopLeft(find.byType(Text)).dx >
          tester.getTopLeft(find.byType(CupertinoTextField)).dx,
      true,
    );
  });

  testWidgets('LTR puts child after prefix', (WidgetTester tester) async {
    const Widget prefix = Text('Enter Value');
    const Widget child = CupertinoTextField();

    await tester.pumpWidget(
      const CupertinoApp(
        home: Center(
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: CupertinoFormRow(prefix: prefix, child: child),
          ),
        ),
      ),
    );

    expect(
      tester.getTopLeft(find.byType(Text)).dx >
          tester.getTopLeft(find.byType(CupertinoTextField)).dx,
      false,
    );
  });

  testWidgets('Shows error widget', (WidgetTester tester) async {
    const Widget error = Text('Error');

    await tester.pumpWidget(
      const CupertinoApp(
        home: Center(
          child: CupertinoFormRow(error: error, child: CupertinoTextField()),
        ),
      ),
    );

    expect(error, tester.widget(find.byType(Text)));
  });

  testWidgets('Shows helper widget', (WidgetTester tester) async {
    const Widget helper = Text('Helper');

    await tester.pumpWidget(
      const CupertinoApp(
        home: Center(
          child: CupertinoFormRow(helper: helper, child: CupertinoTextField()),
        ),
      ),
    );

    expect(helper, tester.widget(find.byType(Text)));
  });

  testWidgets('Shows helper text above error text', (WidgetTester tester) async {
    const Widget helper = Text('Helper');
    const Widget error = CupertinoActivityIndicator();

    await tester.pumpWidget(
      const CupertinoApp(
        home: Center(
          child: CupertinoFormRow(helper: helper, error: error, child: CupertinoTextField()),
        ),
      ),
    );

    expect(
      tester.getTopLeft(find.byType(CupertinoActivityIndicator)).dy >
          tester.getTopLeft(find.byType(Text)).dy,
      true,
    );
  });

  testWidgets('Shows helper in label color and error text in red color', (
    WidgetTester tester,
  ) async {
    const Widget helper = Text('Helper');
    const Widget error = Text('Error');

    await tester.pumpWidget(
      const CupertinoApp(
        home: Center(
          child: CupertinoFormRow(helper: helper, error: error, child: CupertinoTextField()),
        ),
      ),
    );

    final DefaultTextStyle helperTextStyle = tester.widget(find.byType(DefaultTextStyle).first);

    expect(helperTextStyle.style.color, CupertinoColors.label);

    final DefaultTextStyle errorTextStyle = tester.widget(find.byType(DefaultTextStyle).last);

    expect(errorTextStyle.style.color, CupertinoColors.destructiveRed);
  });

  testWidgets('CupertinoFormRow adapts to CupertinoApp dark mode', (WidgetTester tester) async {
    const Widget prefix = Text('Prefix');
    const Widget helper = Text('Helper');

    Widget buildFormRow(Brightness brightness) {
      return CupertinoApp(
        theme: CupertinoThemeData(brightness: brightness),
        home: const Center(
          child: CupertinoFormRow(prefix: prefix, helper: helper, child: CupertinoTextField()),
        ),
      );
    }

    // CupertinoFormRow with light theme.
    await tester.pumpWidget(buildFormRow(Brightness.light));
    RenderParagraph helperParagraph = tester.renderObject(find.text('Helper'));
    final Color expectedLight = CupertinoColors.label.resolveFrom(
      tester.element(find.byType(CupertinoFormRow)),
    );
    expect(helperParagraph.text.style!.color, expectedLight);
    // Text style should not return unresolved color.
    expect(helperParagraph.text.style!.color.toString().contains('UNRESOLVED'), isFalse);
    RenderParagraph prefixParagraph = tester.renderObject(find.text('Prefix'));
    expect(prefixParagraph.text.style!.color, expectedLight);
    // Text style should not return unresolved color.
    expect(prefixParagraph.text.style!.color.toString().contains('UNRESOLVED'), isFalse);

    // CupertinoFormRow with light theme.
    await tester.pumpWidget(buildFormRow(Brightness.dark));
    helperParagraph = tester.renderObject(find.text('Helper'));
    final Color expectedDark = CupertinoColors.label.resolveFrom(
      tester.element(find.byType(CupertinoFormRow)),
    );
    expect(helperParagraph.text.style!.color, expectedDark);
    // Text style should not return unresolved color.
    expect(helperParagraph.text.style!.color.toString().contains('UNRESOLVED'), isFalse);
    prefixParagraph = tester.renderObject(find.text('Prefix'));
    expect(prefixParagraph.text.style!.color, expectedDark);
    // Text style should not return unresolved color.
    expect(prefixParagraph.text.style!.color.toString().contains('UNRESOLVED'), isFalse);
  });

  testWidgets('CupertinoFormRow does not crash at zero area', (WidgetTester tester) async {
    await tester.pumpWidget(
      const CupertinoApp(
        home: Center(
          child: SizedBox.shrink(child: CupertinoFormRow(child: Text('X'))),
        ),
      ),
    );
    expect(tester.getSize(find.byType(CupertinoFormRow)), Size.zero);
  });

  testWidgets('Insets its content 20 from both ends on an iPhone 16 Pro, as iOS 18 forms do', (
    WidgetTester tester,
  ) async {
    tester.view
      ..devicePixelRatio = 3
      ..physicalSize = const Size(402, 874) * 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const CupertinoApp(
        home: Center(
          child: CupertinoFormRow(prefix: Text('Version'), child: Text('1.0')),
        ),
      ),
    );

    final Rect row = tester.getRect(find.byType(CupertinoFormRow));
    expect(tester.getRect(find.text('Version')).left - row.left, 20.0);
    expect(row.right - tester.getRect(find.text('1.0')).right, 20.0);
  });

  testWidgets('Keeps 8 between the prefix and a child that fills the row', (
    WidgetTester tester,
  ) async {
    const childKey = Key('child');
    await tester.pumpWidget(
      const CupertinoApp(
        home: Center(
          child: CupertinoFormRow(
            prefix: Text('Name'),
            child: SizedBox(key: childKey, width: double.infinity, height: 20.0),
          ),
        ),
      ),
    );

    expect(
      tester.getRect(find.byKey(childKey)).left - tester.getRect(find.text('Name')).right,
      8.0,
    );
  });

  final singleLineRows = <String, Widget>{
    'value': const CupertinoFormRow(prefix: Text('Version'), child: Text('1.0')),
    'switch': CupertinoFormRow(
      prefix: const Text('Wi-Fi'),
      child: CupertinoSwitch(value: true, onChanged: (_) {}),
    ),
    'text field': CupertinoTextFormFieldRow(placeholder: 'Email'),
  };
  for (final MapEntry<String, Widget>(key: String name, value: Widget row)
      in singleLineRows.entries) {
    testWidgets('A $name row is 44 tall, as iOS rows are', (WidgetTester tester) async {
      await tester.pumpWidget(CupertinoApp(home: ListView(children: <Widget>[row])));

      expect(tester.getSize(find.byWidget(row)).height, 44.0);
    });
  }

  testWidgets('Gives its prefix 11 above and below, and centres its child beside it', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: ListView(
          children: <Widget>[
            CupertinoFormRow(
              prefix: const Text('Wi-Fi\nnetwork'),
              child: CupertinoSwitch(value: true, onChanged: (_) {}),
            ),
          ],
        ),
      ),
    );

    final Rect row = tester.getRect(find.byType(CupertinoFormRow));
    final Rect prefix = tester.getRect(find.text('Wi-Fi\nnetwork'));
    expect(prefix.top - row.top, 11.0);
    expect(row.bottom - prefix.bottom, 11.0);
    expect(tester.getCenter(find.byType(CupertinoSwitch)).dy, row.center.dy);
  });

  testWidgets('Sets its own height when given its own padding', (WidgetTester tester) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: ListView(
          children: const <Widget>[
            CupertinoFormRow(padding: EdgeInsets.zero, prefix: Text('Name'), child: Text('Ada')),
          ],
        ),
      ),
    );

    expect(
      tester.getSize(find.byType(CupertinoFormRow)).height,
      tester.getSize(find.text('Name')).height,
    );
  });

  testWidgets('Keeps 6 under its error', (WidgetTester tester) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: ListView(
          children: const <Widget>[
            CupertinoFormRow(prefix: Text('Name'), error: Text('Required'), child: Text('Ada')),
          ],
        ),
      ),
    );

    expect(
      tester.getRect(find.byType(CupertinoFormRow)).bottom -
          tester.getRect(find.text('Required')).bottom,
      6.0,
    );
  });
}
