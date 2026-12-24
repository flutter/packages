// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

/// The column a section lays its rows and dividers out in.
Column _rowsColumn(WidgetTester tester) => tester.widget(
  find
      .ancestor(of: find.byType(CupertinoTextFormFieldRow).first, matching: find.byType(Column))
      .first,
);

/// Where each match is drawn, reading elements that share one widget, as a section's dividers do.
Iterable<Rect> _rectsOf(Finder finder) => finder.evaluate().map((Element element) {
  final box = element.renderObject! as RenderBox;
  return box.localToGlobal(Offset.zero) & box.size;
});

/// The cards a section draws its rows on.
final Finder _cards = find.byWidgetPredicate(
  (Widget widget) => widget is DecoratedBox && widget.decoration is ShapeDecoration,
);

/// The hairlines a section draws between and around its rows.
Iterable<Rect> _dividers() =>
    _rectsOf(find.byType(ColoredBox)).where((Rect rect) => rect.height < 1);

void main() {
  testWidgets('Shows header', (WidgetTester tester) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoFormSection(
            header: const Text('Header'),
            children: <Widget>[CupertinoTextFormFieldRow()],
          ),
        ),
      ),
    );

    expect(find.text('Header'), findsOneWidget);
  });

  testWidgets('Shows footer', (WidgetTester tester) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoFormSection(
            footer: const Text('Footer'),
            children: <Widget>[CupertinoTextFormFieldRow()],
          ),
        ),
      ),
    );

    expect(find.text('Footer'), findsOneWidget);
  });

  testWidgets('Shows long dividers in edge-to-edge section part 1', (WidgetTester tester) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(child: CupertinoFormSection(children: <Widget>[CupertinoTextFormFieldRow()])),
      ),
    );

    // Since the children list is reconstructed with dividers in it, the column
    // retrieved should have 3 items for an input [children] param with 1 child.
    expect(_rowsColumn(tester).children.length, 3);
  });

  testWidgets('Shows long dividers in edge-to-edge section part 2', (WidgetTester tester) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoFormSection(
            children: <Widget>[CupertinoTextFormFieldRow(), CupertinoTextFormFieldRow()],
          ),
        ),
      ),
    );

    // Since the children list is reconstructed with dividers in it, the column
    // retrieved should have 5 items for an input [children] param with 2
    // children. Two long dividers, two rows, and one short divider.
    expect(_rowsColumn(tester).children.length, 5);
  });

  testWidgets('Does not show long dividers in insetGrouped section part 1', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoFormSection.insetGrouped(children: <Widget>[CupertinoTextFormFieldRow()]),
        ),
      ),
    );

    // Since the children list is reconstructed without long dividers in it, the
    // column retrieved should have 1 item for an input [children] param with 1
    // child.
    expect(_rowsColumn(tester).children.length, 1);
  });

  testWidgets('Does not show long dividers in insetGrouped section part 2', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      CupertinoApp(
        restorationScopeId: 'App',
        home: Center(
          child: CupertinoFormSection.insetGrouped(
            children: <Widget>[CupertinoTextFormFieldRow(), CupertinoTextFormFieldRow()],
          ),
        ),
      ),
    );

    // Since the children list is reconstructed with short dividers in it, the
    // column retrieved should have 3 items for an input [children] param with 2
    // children. Two long dividers, two rows, and one short divider.
    expect(_rowsColumn(tester).children.length, 3);
  });

  testWidgets('Sets background color for section', (WidgetTester tester) async {
    const Color backgroundColor = CupertinoColors.systemBlue;

    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: CupertinoFormSection(
            backgroundColor: backgroundColor,
            children: <Widget>[CupertinoTextFormFieldRow()],
          ),
        ),
      ),
    );

    final DecoratedBox decoratedBox = tester.widget(find.byType(DecoratedBox).first);
    final boxDecoration = decoratedBox.decoration as BoxDecoration;
    expect(boxDecoration.color, backgroundColor);
  });

  testWidgets('Setting clipBehavior clips children section', (WidgetTester tester) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoFormSection(
            clipBehavior: Clip.antiAlias,
            children: <Widget>[CupertinoTextFormFieldRow()],
          ),
        ),
      ),
    );

    expect(find.byType(ClipRSuperellipse), findsOneWidget);
  });

  testWidgets('Not setting clipBehavior does not produce a RenderClipRSuperellipse object', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(child: CupertinoFormSection(children: <Widget>[CupertinoTextFormFieldRow()])),
      ),
    );

    final Iterable<RenderClipRSuperellipse> renderClips = tester.allRenderObjects
        .whereType<RenderClipRSuperellipse>();
    expect(renderClips, isEmpty);
  });

  testWidgets('Does not double up padding on header', (WidgetTester tester) async {
    const Widget header = Text('Header');

    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoFormSection(
            header: header,
            children: <Widget>[CupertinoTextFormFieldRow()],
          ),
        ),
      ),
    );

    // The test surface's shortest side is 600, which counts as a tablet.
    expect(tester.getTopLeft(find.byWidget(header)), const Offset(16, 17));
  });

  testWidgets('Does not double up padding on footer', (WidgetTester tester) async {
    const Widget footer = Text('Footer');

    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoFormSection(
            footer: footer,
            children: <Widget>[CupertinoTextFormFieldRow()],
          ),
        ),
      ),
    );

    expect(
      tester.getTopLeft(find.byWidget(footer)),
      // The test surface's shortest side is 600, which counts as a tablet.
      offsetMoreOrLessEquals(const Offset(16, 68), epsilon: 1),
    );
  });

  testWidgets('Sets custom margin', (WidgetTester tester) async {
    final Widget child = CupertinoTextFormFieldRow();

    const double margin = 35;

    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoFormSection(
            margin: const EdgeInsets.all(margin),
            children: <Widget>[child],
          ),
        ),
      ),
    );

    expect(
      tester.getTopLeft(find.byWidget(child)),
      offsetMoreOrLessEquals(const Offset(margin, 17.5 + margin), epsilon: 1),
    );
  });

  testWidgets('CupertinoFormSection does not crash at zero area', (WidgetTester tester) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: SizedBox.shrink(
            child: CupertinoFormSection(children: const <Widget>[Text('X'), Text('Y')]),
          ),
        ),
      ),
    );
    expect(tester.getSize(find.byType(CupertinoFormSection)), Size.zero);
  });

  testWidgets('Starts its separators where its rows start their content', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoFormSection.insetGrouped(
            children: <Widget>[
              CupertinoTextFormFieldRow(placeholder: 'Email'),
              CupertinoTextFormFieldRow(placeholder: 'Password'),
            ],
          ),
        ),
      ),
    );

    final Rect separator = _dividers().single;
    expect(separator.left, tester.getRect(find.byType(EditableText).first).left);
  });

  testWidgets("Lines its header and footer up with its rows' content", (WidgetTester tester) async {
    // Long enough to wrap, so the footer fills the width it's given.
    final String footer = 'A footer that runs past the end of a single line. ' * 3;
    await tester.pumpWidget(
      CupertinoApp(
        home: Center(
          child: CupertinoFormSection.insetGrouped(
            header: const Text('Header'),
            footer: Text(footer),
            children: <Widget>[CupertinoTextFormFieldRow(placeholder: 'Email')],
          ),
        ),
      ),
    );

    final Rect text = tester.getRect(find.byType(EditableText));
    expect(tester.getRect(find.text('Header')).left, text.left);
    expect(tester.getRect(find.text(footer)).left, text.left);
    expect(tester.getRect(find.text(footer)).right, text.right);
  });

  final sectionStyles =
      <
        String,
        CupertinoFormSection Function({
          required List<Widget> children,
          Widget? header,
          Widget? footer,
        })
      >{
        'inset grouped': CupertinoFormSection.insetGrouped,
        'edge to edge': CupertinoFormSection.new,
      };
  for (final MapEntry(key: String name, value: section) in sectionStyles.entries) {
    testWidgets('Spaces its sections as iOS 18 forms do, $name', (WidgetTester tester) async {
      await tester.pumpWidget(
        CupertinoApp(
          home: ListView(
            children: <Widget>[
              section(
                header: const Text('First header'),
                footer: const Text('First footer'),
                children: <Widget>[CupertinoTextFormFieldRow()],
              ),
              section(children: <Widget>[CupertinoTextFormFieldRow()]),
              section(children: <Widget>[CupertinoTextFormFieldRow()]),
              section(
                header: const Text('Last header'),
                children: <Widget>[CupertinoTextFormFieldRow()],
              ),
            ],
          ),
        ),
      );

      final List<Rect> cards = _rectsOf(_cards).toList();
      final Rect firstHeader = tester.getRect(find.text('First header'));
      final Rect firstFooter = tester.getRect(find.text('First footer'));
      expect(firstHeader.top, moreOrLessEquals(17.0));
      expect(cards[0].top - firstHeader.bottom, moreOrLessEquals(6.0));
      expect(firstFooter.top - cards[0].bottom, moreOrLessEquals(6.0));
      // 12 under a footer, then 17.5 over a card with no header.
      expect(cards[1].top - firstFooter.bottom, moreOrLessEquals(29.5));
      // 17.5 under a card with no footer, then 17.5 over one with no header.
      expect(cards[2].top - cards[1].bottom, moreOrLessEquals(35.0));
      // 17.5 under a card with no footer, then 17 over a header.
      expect(
        tester.getRect(find.text('Last header')).top - cards[2].bottom,
        moreOrLessEquals(34.5),
      );
    });
  }

  // Measured on iOS 18.5 simulators.
  const devices = <String, (Size, double)>{
    'iPhone SE': (Size(375, 667), 16),
    'iPhone 16e': (Size(390, 844), 16),
    'iPhone 16': (Size(393, 852), 20),
    'iPhone 16 Pro in landscape': (Size(874, 402), 20),
    'iPad': (Size(820, 1180), 16),
  };
  for (final MapEntry(key: String name, value: section) in sectionStyles.entries) {
    for (final MapEntry(key: String device, value: (Size size, double inset)) in devices.entries) {
      testWidgets('Insets by ${inset.round()} on an $device, as iOS does, $name', (
        WidgetTester tester,
      ) async {
        tester.view
          ..devicePixelRatio = 3
          ..physicalSize = size * 3;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(
          CupertinoApp(
            home: ListView(
              children: <Widget>[
                section(
                  header: const Text('Header'),
                  children: <Widget>[CupertinoTextFormFieldRow(), CupertinoTextFormFieldRow()],
                ),
              ],
            ),
          ),
        );

        final Rect card = _rectsOf(_cards).single;
        // Only the inset-grouped card stands off the screen's edges.
        expect(card.left, name == 'inset grouped' ? inset : 0.0);
        expect(tester.getRect(find.byType(EditableText).first).left - card.left, inset);
        expect(
          _dividers().where((Rect rect) => rect.left > card.left).single.left - card.left,
          inset,
        );
        expect(tester.getRect(find.text('Header')).left - card.left, inset);
      });
    }
  }

  testWidgets('Keeps a margin it is given, on any device', (WidgetTester tester) async {
    tester.view
      ..devicePixelRatio = 3
      ..physicalSize = const Size(375, 667) * 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      CupertinoApp(
        home: ListView(
          children: <Widget>[
            CupertinoFormSection.insetGrouped(
              margin: const EdgeInsets.symmetric(horizontal: 30),
              children: <Widget>[CupertinoTextFormFieldRow()],
            ),
          ],
        ),
      ),
    );

    expect(_rectsOf(_cards).single.left, 30.0);
  });
}
