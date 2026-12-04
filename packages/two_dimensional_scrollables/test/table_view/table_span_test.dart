// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

void main() {
  group('TableSpanExtent', () {
    test('FixedTableSpanExtent', () {
      var extent = const FixedTableSpanExtent(150);
      expect(
        extent.calculateExtent(
          const TableSpanExtentDelegate(precedingExtent: 0, viewportExtent: 0),
        ),
        150,
      );
      expect(
        extent.calculateExtent(
          const TableSpanExtentDelegate(precedingExtent: 100, viewportExtent: 1000),
        ),
        150,
      );
      // asserts value is valid
      expect(
        () {
          extent = FixedTableSpanExtent(-100);
        },
        throwsA(
          isA<AssertionError>().having(
            (AssertionError error) => error.toString(),
            'description',
            contains('pixels >= 0.0'),
          ),
        ),
      );
    });

    test('FractionalTableSpanExtent', () {
      var extent = const FractionalTableSpanExtent(0.5);
      expect(
        extent.calculateExtent(
          const TableSpanExtentDelegate(precedingExtent: 0, viewportExtent: 0),
        ),
        0.0,
      );
      expect(
        extent.calculateExtent(
          const TableSpanExtentDelegate(precedingExtent: 100, viewportExtent: 1000),
        ),
        500,
      );
      // asserts value is valid
      expect(
        () {
          extent = FractionalTableSpanExtent(-20);
        },
        throwsA(
          isA<AssertionError>().having(
            (AssertionError error) => error.toString(),
            'description',
            contains('fraction >= 0.0'),
          ),
        ),
      );
    });

    test('RemainingTableSpanExtent', () {
      const extent = RemainingTableSpanExtent();
      expect(
        extent.calculateExtent(
          const TableSpanExtentDelegate(precedingExtent: 0, viewportExtent: 0),
        ),
        0.0,
      );
      expect(
        extent.calculateExtent(
          const TableSpanExtentDelegate(precedingExtent: 100, viewportExtent: 1000),
        ),
        900,
      );
    });

    test('CombiningTableSpanExtent', () {
      final extent = CombiningTableSpanExtent(
        const FixedTableSpanExtent(100),
        const RemainingTableSpanExtent(),
        (double a, double b) {
          return a + b;
        },
      );
      expect(
        extent.calculateExtent(
          const TableSpanExtentDelegate(precedingExtent: 0, viewportExtent: 0),
        ),
        100,
      );
      expect(
        extent.calculateExtent(
          const TableSpanExtentDelegate(precedingExtent: 100, viewportExtent: 1000),
        ),
        1000,
      );
    });

    test('MaxTableSpanExtent', () {
      const extent = MaxTableSpanExtent(FixedTableSpanExtent(100), RemainingTableSpanExtent());
      expect(
        extent.calculateExtent(
          const TableSpanExtentDelegate(precedingExtent: 0, viewportExtent: 0),
        ),
        100,
      );
      expect(
        extent.calculateExtent(
          const TableSpanExtentDelegate(precedingExtent: 100, viewportExtent: 1000),
        ),
        900,
      );
    });

    test('MinTableSpanExtent', () {
      const extent = MinTableSpanExtent(FixedTableSpanExtent(100), RemainingTableSpanExtent());
      expect(
        extent.calculateExtent(
          const TableSpanExtentDelegate(precedingExtent: 0, viewportExtent: 0),
        ),
        0,
      );
      expect(
        extent.calculateExtent(
          const TableSpanExtentDelegate(precedingExtent: 100, viewportExtent: 1000),
        ),
        100,
      );
    });
  });

  test('TableSpanDecoration', () {
    var decoration = const TableSpanDecoration(color: Color(0xffff0000));
    final canvas = TestCanvas();
    const rect = Rect.fromLTWH(0, 0, 10, 10);
    final details = TableSpanDecorationPaintDetails(
      canvas: canvas,
      rect: rect,
      axisDirection: AxisDirection.down,
    );
    final radius = BorderRadius.circular(10.0);
    decoration.paint(details);
    expect(canvas.rect, rect);
    expect(canvas.paint.color, const Color(0xffff0000));
    expect(canvas.paint.isAntiAlias, isFalse);
    final border = TestTableSpanBorder(leading: const BorderSide());
    decoration = TableSpanDecoration(border: border, borderRadius: radius);
    decoration.paint(details);
    expect(border.details, details);
    expect(border.radius, radius);
  });

  group('Decoration rects account for reversed axes', () {
    late ScrollController verticalController;
    late ScrollController horizontalController;

    setUp(() {
      verticalController = ScrollController();
      horizontalController = ScrollController();
    });

    tearDown(() {
      verticalController.dispose();
      horizontalController.dispose();
    });

    TableViewCell buildCell(BuildContext context, TableVicinity vicinity) {
      return const TableViewCell(child: SizedBox.shrink());
    }

    TableSpan buildSpan(bool isColumn) {
      return TableSpan(
        extent: const FixedTableSpanExtent(100),
        foregroundDecoration: TableSpanDecoration(
          color: isColumn ? const Color(0xFFE1BEE7) : const Color(0xFFBBDEFB),
        ),
      );
    }

    testWidgets('Vertical main axis, vertical reversed', (WidgetTester tester) async {
      final table = TableView.builder(
        // Pin cacheExtent so assertions do not depend on the framework default.
        cacheExtent: 250.0,
        verticalDetails: ScrollableDetails.vertical(controller: verticalController, reverse: true),
        horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
        rowCount: 10,
        columnCount: 10,
        rowBuilder: (_) => buildSpan(false),
        columnBuilder: (_) => buildSpan(true),
        cellBuilder: buildCell,
      );
      await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: table));
      await tester.pumpAndSettle();

      expect(
        find.byType(TableViewport),
        paints
          // Rows first, bottom to top for reversed axis
          ..rect(
            rect: const Rect.fromLTRB(0.0, 500.0, 1000.0, 600.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(0.0, 400.0, 1000.0, 500.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(0.0, 300.0, 1000.0, 400.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(0.0, 200.0, 1000.0, 300.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(0.0, 100.0, 1000.0, 200.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 1000.0, 100.0), color: const Color(0xffbbdefb))
          ..rect(
            rect: const Rect.fromLTRB(0.0, -100.0, 1000.0, 0.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(0.0, -200.0, 1000.0, -100.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(0.0, -300.0, 1000.0, -200.0),
            color: const Color(0xffbbdefb),
          )
          // Columns next
          ..rect(
            rect: const Rect.fromLTRB(0.0, -300.0, 100.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(100.0, -300.0, 200.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(200.0, -300.0, 300.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(300.0, -300.0, 400.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(400.0, -300.0, 500.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(500.0, -300.0, 600.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(600.0, -300.0, 700.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(700.0, -300.0, 800.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(800.0, -300.0, 900.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(900.0, -300.0, 1000.0, 600.0),
            color: const Color(0xffe1bee7),
          ),
      );
    });

    testWidgets('Vertical main axis, horizontal reversed', (WidgetTester tester) async {
      final table = TableView.builder(
        // Pin cacheExtent so assertions do not depend on the framework default.
        cacheExtent: 250.0,
        verticalDetails: ScrollableDetails.vertical(controller: verticalController),
        horizontalDetails: ScrollableDetails.horizontal(
          controller: horizontalController,
          reverse: true,
        ),
        rowCount: 10,
        columnCount: 10,
        rowBuilder: (_) => buildSpan(false),
        columnBuilder: (_) => buildSpan(true),
        cellBuilder: buildCell,
      );
      await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: table));
      await tester.pumpAndSettle();

      expect(
        find.byType(TableViewport),
        paints
          // Rows first
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 0.0, 800.0, 100.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 100.0, 800.0, 200.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 200.0, 800.0, 300.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 300.0, 800.0, 400.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 400.0, 800.0, 500.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 500.0, 800.0, 600.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 600.0, 800.0, 700.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 700.0, 800.0, 800.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 800.0, 800.0, 900.0),
            color: const Color(0xffbbdefb),
          )
          // Columns next, right to left for reversed axis
          ..rect(
            rect: const Rect.fromLTRB(700.0, 0.0, 800.0, 900.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(600.0, 0.0, 700.0, 900.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(500.0, 0.0, 600.0, 900.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(400.0, 0.0, 500.0, 900.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(300.0, 0.0, 400.0, 900.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(200.0, 0.0, 300.0, 900.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(100.0, 0.0, 200.0, 900.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 100.0, 900.0), color: const Color(0xffe1bee7))
          ..rect(rect: const Rect.fromLTRB(-100.0, 0.0, 0.0, 900.0), color: const Color(0xffe1bee7))
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 0.0, -100.0, 900.0),
            color: const Color(0xffe1bee7),
          ),
      );
    });

    testWidgets('Vertical main axis, both reversed', (WidgetTester tester) async {
      final table = TableView.builder(
        // Pin cacheExtent so assertions do not depend on the framework default.
        cacheExtent: 250.0,
        verticalDetails: ScrollableDetails.vertical(controller: verticalController, reverse: true),
        horizontalDetails: ScrollableDetails.horizontal(
          controller: horizontalController,
          reverse: true,
        ),
        rowCount: 10,
        columnCount: 10,
        rowBuilder: (_) => buildSpan(false),
        columnBuilder: (_) => buildSpan(true),
        cellBuilder: buildCell,
      );
      await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: table));
      await tester.pumpAndSettle();

      expect(
        find.byType(TableViewport),
        paints
          // Rows first, bottom to top for reversed axis
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 500.0, 800.0, 600.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 400.0, 800.0, 500.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 300.0, 800.0, 400.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 200.0, 800.0, 300.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 100.0, 800.0, 200.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 0.0, 800.0, 100.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, -100.0, 800.0, 0.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, -200.0, 800.0, -100.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, -300.0, 800.0, -200.0),
            color: const Color(0xffbbdefb),
          )
          // Columns next, right to left for reversed axis
          ..rect(
            rect: const Rect.fromLTRB(700.0, -300.0, 800.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(600.0, -300.0, 700.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(500.0, -300.0, 600.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(400.0, -300.0, 500.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(300.0, -300.0, 400.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(200.0, -300.0, 300.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(100.0, -300.0, 200.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(0.0, -300.0, 100.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(-100.0, -300.0, 0.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, -300.0, -100.0, 600.0),
            color: const Color(0xffe1bee7),
          ),
      );
    });

    testWidgets('Horizontal main axis, vertical reversed', (WidgetTester tester) async {
      final table = TableView.builder(
        // Pin cacheExtent so assertions do not depend on the framework default.
        cacheExtent: 250.0,
        mainAxis: Axis.horizontal,
        verticalDetails: ScrollableDetails.vertical(controller: verticalController, reverse: true),
        horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
        rowCount: 10,
        columnCount: 10,
        rowBuilder: (_) => buildSpan(false),
        columnBuilder: (_) => buildSpan(true),
        cellBuilder: buildCell,
      );
      await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: table));
      await tester.pumpAndSettle();

      expect(
        find.byType(TableViewport),
        paints
          // Columns first
          ..rect(
            rect: const Rect.fromLTRB(0.0, -300.0, 100.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(100.0, -300.0, 200.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(200.0, -300.0, 300.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(300.0, -300.0, 400.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(400.0, -300.0, 500.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(500.0, -300.0, 600.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(600.0, -300.0, 700.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(700.0, -300.0, 800.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(800.0, -300.0, 900.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(900.0, -300.0, 1000.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          // Rows next, bottom to top for reversed axis
          ..rect(
            rect: const Rect.fromLTRB(0.0, 500.0, 1000.0, 600.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(0.0, 400.0, 1000.0, 500.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(0.0, 300.0, 1000.0, 400.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(0.0, 200.0, 1000.0, 300.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(0.0, 100.0, 1000.0, 200.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 1000.0, 100.0), color: const Color(0xffbbdefb))
          ..rect(
            rect: const Rect.fromLTRB(0.0, -100.0, 1000.0, 0.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(0.0, -200.0, 1000.0, -100.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(0.0, -300.0, 1000.0, -200.0),
            color: const Color(0xffbbdefb),
          ),
      );
    });

    testWidgets('Horizontal main axis, horizontal reversed', (WidgetTester tester) async {
      final table = TableView.builder(
        // Pin cacheExtent so assertions do not depend on the framework default.
        cacheExtent: 250.0,
        mainAxis: Axis.horizontal,
        verticalDetails: ScrollableDetails.vertical(controller: verticalController),
        horizontalDetails: ScrollableDetails.horizontal(
          controller: horizontalController,
          reverse: true,
        ),
        rowCount: 10,
        columnCount: 10,
        rowBuilder: (_) => buildSpan(false),
        columnBuilder: (_) => buildSpan(true),
        cellBuilder: buildCell,
      );
      await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: table));
      await tester.pumpAndSettle();

      expect(
        find.byType(TableViewport),
        paints
          // Columns first, right to left for reversed axis
          ..rect(
            rect: const Rect.fromLTRB(700.0, 0.0, 800.0, 900.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(600.0, 0.0, 700.0, 900.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(500.0, 0.0, 600.0, 900.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(400.0, 0.0, 500.0, 900.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(300.0, 0.0, 400.0, 900.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(200.0, 0.0, 300.0, 900.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(100.0, 0.0, 200.0, 900.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 100.0, 900.0), color: const Color(0xffe1bee7))
          ..rect(rect: const Rect.fromLTRB(-100.0, 0.0, 0.0, 900.0), color: const Color(0xffe1bee7))
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 0.0, -100.0, 900.0),
            color: const Color(0xffe1bee7),
          )
          // Rows next
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 0.0, 800.0, 100.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 100.0, 800.0, 200.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 200.0, 800.0, 300.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 300.0, 800.0, 400.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 400.0, 800.0, 500.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 500.0, 800.0, 600.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 600.0, 800.0, 700.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 700.0, 800.0, 800.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 800.0, 800.0, 900.0),
            color: const Color(0xffbbdefb),
          ),
      );
    });

    testWidgets('Horizontal main axis, both reversed', (WidgetTester tester) async {
      final table = TableView.builder(
        // Pin cacheExtent so assertions do not depend on the framework default.
        cacheExtent: 250.0,
        mainAxis: Axis.horizontal,
        verticalDetails: ScrollableDetails.vertical(controller: verticalController, reverse: true),
        horizontalDetails: ScrollableDetails.horizontal(
          controller: horizontalController,
          reverse: true,
        ),
        rowCount: 10,
        columnCount: 10,
        rowBuilder: (_) => buildSpan(false),
        columnBuilder: (_) => buildSpan(true),
        cellBuilder: buildCell,
      );
      await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr, child: table));
      await tester.pumpAndSettle();

      expect(
        find.byType(TableViewport),
        paints
          // Columns first, right to left for reversed axis
          ..rect(
            rect: const Rect.fromLTRB(700.0, -300.0, 800.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(600.0, -300.0, 700.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(500.0, -300.0, 600.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(400.0, -300.0, 500.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(300.0, -300.0, 400.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(200.0, -300.0, 300.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(100.0, -300.0, 200.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(0.0, -300.0, 100.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(-100.0, -300.0, 0.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, -300.0, -100.0, 600.0),
            color: const Color(0xffe1bee7),
          )
          // Rows next, bottom to top for reversed axis
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 500.0, 800.0, 600.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 400.0, 800.0, 500.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 300.0, 800.0, 400.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 200.0, 800.0, 300.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 100.0, 800.0, 200.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, 0.0, 800.0, 100.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, -100.0, 800.0, 0.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, -200.0, 800.0, -100.0),
            color: const Color(0xffbbdefb),
          )
          ..rect(
            rect: const Rect.fromLTRB(-200.0, -300.0, 800.0, -200.0),
            color: const Color(0xffbbdefb),
          ),
      );
    });

    testWidgets('paints borders correctly when cross axis is reversed (TableView)', (
      WidgetTester tester,
    ) async {
      // Regression test for https://github.com/flutter/flutter/issues/177117
      final tableView = TableView.builder(
        horizontalDetails: const ScrollableDetails.horizontal(reverse: true),
        rowCount: 1,
        columnCount: 1,
        columnBuilder: (int index) => const TableSpan(
          extent: FixedTableSpanExtent(200.0),
          foregroundDecoration: TableSpanDecoration(
            border: TableSpanBorder(leading: BorderSide(color: Colors.orange, width: 3)),
          ),
        ),
        rowBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(200.0)),
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: Container(height: 200, width: 200, color: Colors.grey.withValues(alpha: 0.5)),
          );
        },
      );

      tester.view.physicalSize = const Size(400, 400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: tableView)));
      await tester.pumpAndSettle();

      expect(
        find.byType(TableViewport),
        paints..path(
          includes: <Offset>[const Offset(400.0, 0.0), const Offset(400.0, 200.0)],
          color: const Color(0xffff9800),
        ),
      );
    });

    testWidgets('paints borders correctly when vertical scrolling is reversed (TableView)', (
      WidgetTester tester,
    ) async {
      // Regression test for https://github.com/flutter/flutter/issues/177117
      final tableView = TableView.builder(
        verticalDetails: const ScrollableDetails.vertical(reverse: true),
        rowCount: 1,
        columnCount: 1,
        columnBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(200.0)),
        rowBuilder: (int index) => const TableSpan(
          extent: FixedTableSpanExtent(200.0),
          foregroundDecoration: TableSpanDecoration(
            border: TableSpanBorder(leading: BorderSide(color: Colors.orange, width: 3)),
          ),
        ),
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: Container(height: 200, width: 200, color: Colors.grey.withValues(alpha: 0.5)),
          );
        },
      );

      tester.view.physicalSize = const Size(400, 400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: tableView)));
      await tester.pumpAndSettle();

      expect(
        find.byType(TableViewport),
        paints..path(
          includes: <Offset>[const Offset(0.0, 400.0), const Offset(200.0, 400.0)],
          color: const Color(0xffff9800),
        ),
      );
    });

    testWidgets(
      'TableView row decoration rect is correct when vertical axis is reversed and padding is used',
      (WidgetTester tester) async {
        // Regression test for https://github.com/flutter/flutter/issues/177117
        final tableView = TableView.builder(
          verticalDetails: const ScrollableDetails.vertical(reverse: true),
          rowCount: 1,
          columnCount: 1,
          columnBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(200.0)),
          rowBuilder: (int index) => const TableSpan(
            extent: FixedTableSpanExtent(200.0),
            padding: TableSpanPadding(leading: 10.0, trailing: 20.0),
            backgroundDecoration: TableSpanDecoration(color: Colors.red),
          ),
          cellBuilder: (_, TableVicinity vicinity) {
            return TableViewCell(child: Container(width: 200, height: 200, color: Colors.blue));
          },
        );

        tester.view.physicalSize = const Size(400, 400);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(MaterialApp(home: Scaffold(body: tableView)));
        await tester.pumpAndSettle();

        // Since vertical is reversed, row 0 is at the bottom (y=400).
        // Leading padding covers from y=390 to y=400.
        // Trailing padding covers from y=170 to y=190.
        // Content covers from y=190 to y=390.
        expect(
          find.byType(TableViewport),
          paints..rect(rect: const Rect.fromLTRB(0.0, 170.0, 200.0, 400.0), color: Colors.red),
        );
      },
    );
  });

  group('merged cell decorations', () {
    // Visualizing test cases in this group of tests ----------
    // For each test configuration, these 3 scenarios are validated.
    // Each test represents a permutation of
    // TableView.mainAxis vertical (default) and horizontal, with
    //  - natural scroll directions
    //  - vertical reversed
    //  - horizontal reversed
    //  - both reversed

    // Scenario 1
    // Cluster of merged rows (M) surrounded by regular cells (...).
    // This tiered scenario verifies that the correct decoration is applied
    // for merged rows.
    // +---------+--------+--------+
    // | M(0,0)//|////////|////////|
    // |/////////|////////|////////|
    // +/////////+--------+--------+
    // |/////////| M(1,1) |        |
    // |/////////|        |        |
    // +---------+        +--------+
    // |         |        | M(2,2) |
    // |         |        |        |
    // +---------+--------+        +
    // |*********|********|        |
    // |*********|********|        |
    // +---------+--------+--------+
    final scenario1MergedRows = <TableVicinity, (int, int)>{
      TableVicinity.zero: (0, 2),
      TableVicinity.zero.copyWith(row: 1): (0, 2),
      const TableVicinity(row: 1, column: 1): (1, 2),
      const TableVicinity(row: 2, column: 1): (1, 2),
      const TableVicinity(row: 2, column: 2): (2, 2),
      const TableVicinity(row: 3, column: 2): (2, 2),
    };

    TableView buildScenario1({bool reverseVertical = false, bool reverseHorizontal = false}) {
      return TableView.builder(
        verticalDetails: ScrollableDetails.vertical(reverse: reverseVertical),
        horizontalDetails: ScrollableDetails.horizontal(reverse: reverseHorizontal),
        columnCount: 3,
        rowCount: 4,
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            rowMergeStart: scenario1MergedRows[vicinity]?.$1,
            rowMergeSpan: scenario1MergedRows[vicinity]?.$2,
            child: const SizedBox.expand(),
          );
        },
        columnBuilder: (_) {
          return const TableSpan(extent: FixedTableSpanExtent(100.0));
        },
        rowBuilder: (int index) {
          Color? color;
          switch (index) {
            case 0:
              color = const Color(0xFF2196F3);
            case 3:
              color = const Color(0xFF4CAF50);
          }
          return TableSpan(
            extent: const FixedTableSpanExtent(100.0),
            backgroundDecoration: color == null ? null : TableSpanDecoration(color: color),
          );
        },
      );
    }

    // Scenario 2
    // Cluster of merged cells (M) surrounded by regular cells (...).
    // This tiered scenario verifies that the correct decoration is applied
    // to merged columns.
    // +--------+--------+--------+--------+
    // | M(0,0)//////////|********|        |
    // |/////////////////|********|        |
    // +--------+--------+--------+--------+
    // |////////| M(1,1)          |        |
    // |////////|                 |        |
    // +--------+--------+--------+--------+
    // |////////|        |M(2,2)***********|
    // |////////|        |*****************|
    // +--------+--------+--------+--------+
    final scenario2MergedColumns = <TableVicinity, (int, int)>{
      TableVicinity.zero: (0, 2),
      TableVicinity.zero.copyWith(column: 1): (0, 2),
      const TableVicinity(row: 1, column: 1): (1, 2),
      const TableVicinity(row: 1, column: 2): (1, 2),
      const TableVicinity(row: 2, column: 2): (2, 2),
      const TableVicinity(row: 2, column: 3): (2, 2),
    };

    TableView buildScenario2({bool reverseVertical = false, bool reverseHorizontal = false}) {
      return TableView.builder(
        verticalDetails: ScrollableDetails.vertical(reverse: reverseVertical),
        horizontalDetails: ScrollableDetails.horizontal(reverse: reverseHorizontal),
        columnCount: 4,
        rowCount: 3,
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            columnMergeStart: scenario2MergedColumns[vicinity]?.$1,
            columnMergeSpan: scenario2MergedColumns[vicinity]?.$2,
            child: const SizedBox.expand(),
          );
        },
        rowBuilder: (_) {
          return const TableSpan(extent: FixedTableSpanExtent(100.0));
        },
        columnBuilder: (int index) {
          Color? color;
          switch (index) {
            case 0:
              color = const Color(0xFF2196F3);
            case 2:
              color = const Color(0xFF4CAF50);
          }
          return TableSpan(
            extent: const FixedTableSpanExtent(100.0),
            backgroundDecoration: color == null ? null : TableSpanDecoration(color: color),
          );
        },
      );
    }

    // Scenario 3
    // Cluster of merged cells (M) surrounded by regular cells (...).
    // This tiered scenario verifies that the correct decoration is applied
    // for merged cells over both rows and columns.
    // \\ = blue
    // // = green
    // XX = intersection
    // +--------+--------+--------+--------+
    // | M(0,0)XXXXXXXXXX|\\\\\\\\|XXXXXXXX|
    // |XXXXXXXXXXXXXXXXX|\\\\\\\\|XXXXXXXX|
    // +XXXXXXXXXXXXXXXXX+--------+--------+
    // |XXXXXXXXXXXXXXXXX| M(1,2)          |
    // |XXXXXXXXXXXXXXXXX|                 |
    // +--------+--------+                 |
    // |////////|        |                 |
    // |////////|        |                 |
    // +--------+--------+--------+--------+
    final scenario3MergedRows = <TableVicinity, (int, int)>{
      TableVicinity.zero: (0, 2),
      const TableVicinity(row: 1, column: 0): (0, 2),
      const TableVicinity(row: 0, column: 1): (0, 2),
      const TableVicinity(row: 1, column: 1): (0, 2),
      const TableVicinity(row: 1, column: 2): (1, 2),
      const TableVicinity(row: 2, column: 2): (1, 2),
      const TableVicinity(row: 1, column: 3): (1, 2),
      const TableVicinity(row: 2, column: 3): (1, 2),
    };
    final scenario3MergedColumns = <TableVicinity, (int, int)>{
      TableVicinity.zero: (0, 2),
      const TableVicinity(row: 1, column: 0): (0, 2),
      const TableVicinity(row: 0, column: 1): (0, 2),
      const TableVicinity(row: 1, column: 1): (0, 2),
      const TableVicinity(row: 1, column: 2): (2, 2),
      const TableVicinity(row: 2, column: 2): (2, 2),
      const TableVicinity(row: 1, column: 3): (2, 2),
      const TableVicinity(row: 2, column: 3): (2, 2),
    };

    TableView buildScenario3({
      Axis mainAxis = Axis.vertical,
      bool reverseVertical = false,
      bool reverseHorizontal = false,
    }) {
      return TableView.builder(
        mainAxis: mainAxis,
        verticalDetails: ScrollableDetails.vertical(reverse: reverseVertical),
        horizontalDetails: ScrollableDetails.horizontal(reverse: reverseHorizontal),
        columnCount: 4,
        rowCount: 3,
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            columnMergeStart: scenario3MergedColumns[vicinity]?.$1,
            columnMergeSpan: scenario3MergedColumns[vicinity]?.$2,
            rowMergeStart: scenario3MergedRows[vicinity]?.$1,
            rowMergeSpan: scenario3MergedRows[vicinity]?.$2,
            child: const SizedBox.expand(),
          );
        },
        rowBuilder: (int index) {
          Color? color;
          switch (index) {
            case 0:
              color = const Color(0xFF2196F3);
          }
          return TableSpan(
            extent: const FixedTableSpanExtent(100.0),
            backgroundDecoration: color == null ? null : TableSpanDecoration(color: color),
          );
        },
        columnBuilder: (int index) {
          Color? color;
          switch (index) {
            case 0:
            case 3:
              color = const Color(0xFF4CAF50);
          }
          return TableSpan(
            extent: const FixedTableSpanExtent(100.0),
            backgroundDecoration: color == null ? null : TableSpanDecoration(color: color),
          );
        },
      );
    }

    testWidgets('Vertical main axis, natural scroll directions', (WidgetTester tester) async {
      // Scenario 1
      await tester.pumpWidget(buildScenario1());
      expect(
        find.byType(TableViewport),
        paints
          // Top row decorations
          ..rect(
            rect: const Rect.fromLTRB(0.0, 0.0, 100.0, 200.0), // M(0,0)
            color: const Color(0xFF2196F3),
          )
          ..rect(
            // Rest of the unmerged first row
            rect: const Rect.fromLTRB(100.0, 0.0, 300.0, 100.0),
            color: const Color(0xFF2196F3),
          )
          // Bottom row decoration, does not extend into last column
          ..rect(
            rect: const Rect.fromLTRB(0.0, 300.0, 200.0, 400.0),
            color: const Color(0xff4caf50),
          ),
      );

      // Scenario 2
      await tester.pumpWidget(buildScenario2());
      expect(
        find.byType(TableViewport),
        paints
          // First column decorations
          ..rect(
            rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 100.0), // M(0,0)
            color: const Color(0xFF2196F3),
          )
          ..rect(
            // Rest of the unmerged first column
            rect: const Rect.fromLTRB(0.0, 100.0, 100.0, 300.0),
            color: const Color(0xFF2196F3),
          )
          // Third column decorations, does not extend into last column
          ..rect(
            // Unmerged section
            rect: const Rect.fromLTRB(200.0, 0.0, 300.0, 100.0),
            color: const Color(0xff4caf50),
          )
          ..rect(
            rect: const Rect.fromLTRB(200.0, 200.0, 400.0, 300.0), // M(2,2)
            color: const Color(0xff4caf50),
          ),
      );

      // Scenario 3
      await tester.pumpWidget(buildScenario3());
      expect(
        find.byType(TableViewport),
        paints
          // Row decorations
          ..rect(
            rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0), // M(0,0)
            color: const Color(0xFF2196F3),
          )
          ..rect(
            // Rest of the unmerged first row
            rect: const Rect.fromLTRB(200.0, 0.0, 400.0, 100.0),
            color: const Color(0xFF2196F3),
          )
          // Column decorations
          ..rect(
            rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0), // M(0,0)
            color: const Color(0xff4caf50),
          )
          ..rect(
            // Rest of the first column
            rect: const Rect.fromLTRB(0.0, 200.0, 100.0, 300.0),
            color: const Color(0xff4caf50),
          )
          ..rect(
            rect: const Rect.fromLTRB(300.0, 0.0, 400.0, 100.0), // Last column
            color: const Color(0xff4caf50),
          ),
      );
    });

    testWidgets('Vertical main axis, vertical reversed', (WidgetTester tester) async {
      // Scenario 1
      await tester.pumpWidget(buildScenario1(reverseVertical: true));
      expect(
        find.byType(TableViewport),
        paints
          // Bottom row decorations
          ..rect(
            rect: const Rect.fromLTRB(0.0, 400.0, 100.0, 600.0), // M(0,0)
            color: const Color(0xFF2196F3),
          )
          ..rect(
            // Rest of the unmerged first row
            rect: const Rect.fromLTRB(100.0, 500.0, 300.0, 600.0),
            color: const Color(0xFF2196F3),
          )
          // Top row decoration, does not extend into last column
          ..rect(
            rect: const Rect.fromLTRB(0.0, 200.0, 200.0, 300.0),
            color: const Color(0xff4caf50),
          ),
      );

      // Scenario 2
      await tester.pumpWidget(buildScenario2(reverseVertical: true));
      expect(
        find.byType(TableViewport),
        paints
          // First column decorations
          ..rect(
            rect: const Rect.fromLTRB(0.0, 500.0, 200.0, 600.0), // M(0,0)
            color: const Color(0xFF2196F3),
          )
          ..rect(
            // Rest of the unmerged first column
            rect: const Rect.fromLTRB(0.0, 300.0, 100.0, 500.0),
            color: const Color(0xFF2196F3),
          )
          // Third column decorations, does not extend into last column
          ..rect(
            // Unmerged section
            rect: const Rect.fromLTRB(200.0, 500.0, 300.0, 600.0),
            color: const Color(0xff4caf50),
          )
          ..rect(
            rect: const Rect.fromLTRB(200.0, 300.0, 400.0, 400.0), // M(2,2)
            color: const Color(0xff4caf50),
          ),
      );

      // Scenario 3
      await tester.pumpWidget(buildScenario3(reverseVertical: true));
      expect(
        find.byType(TableViewport),
        paints
          // Row decorations
          ..rect(
            rect: const Rect.fromLTRB(0.0, 400.0, 200.0, 600.0), // M(0,0)
            color: const Color(0xFF2196F3),
          )
          ..rect(
            // Rest of the unmerged first row
            rect: const Rect.fromLTRB(200.0, 500.0, 400.0, 600.0),
            color: const Color(0xFF2196F3),
          )
          // Column decorations
          ..rect(
            rect: const Rect.fromLTRB(0.0, 400.0, 200.0, 600.0), // M(0,0)
            color: const Color(0xff4caf50),
          )
          ..rect(
            // Rest of the first column
            rect: const Rect.fromLTRB(0.0, 300.0, 100.0, 400.0),
            color: const Color(0xff4caf50),
          )
          ..rect(
            rect: const Rect.fromLTRB(300.0, 500.0, 400.0, 600.0), // Last column
            color: const Color(0xff4caf50),
          ),
      );
    });

    testWidgets('Vertical main axis, horizontal reversed', (WidgetTester tester) async {
      // Scenario 1
      await tester.pumpWidget(buildScenario1(reverseHorizontal: true));
      expect(
        find.byType(TableViewport),
        paints
          // Top row decorations
          ..rect(
            rect: const Rect.fromLTRB(700.0, 0.0, 800.0, 200.0), // M(0,0)
            color: const Color(0xFF2196F3),
          )
          ..rect(
            // Rest of the unmerged first row
            rect: const Rect.fromLTRB(500.0, 0.0, 700.0, 100.0),
            color: const Color(0xFF2196F3),
          )
          // Bottom row decoration, does not extend into last column
          ..rect(
            rect: const Rect.fromLTRB(600.0, 300.0, 800.0, 400.0),
            color: const Color(0xff4caf50),
          ),
      );

      // Scenario 2
      await tester.pumpWidget(buildScenario2(reverseHorizontal: true));
      expect(
        find.byType(TableViewport),
        paints
          // First column decorations
          ..rect(
            rect: const Rect.fromLTRB(600.0, 0.0, 800.0, 100.0), // M(0,0)
            color: const Color(0xFF2196F3),
          )
          ..rect(
            // Rest of the unmerged first column
            rect: const Rect.fromLTRB(700.0, 100.0, 800.0, 300.0),
            color: const Color(0xFF2196F3),
          )
          // Third column decorations, does not extend into last column
          ..rect(
            // Unmerged section
            rect: const Rect.fromLTRB(500.0, 0.0, 600.0, 100.0),
            color: const Color(0xff4caf50),
          )
          ..rect(
            rect: const Rect.fromLTRB(400.0, 200.0, 600.0, 300.0), // M(2,2)
            color: const Color(0xff4caf50),
          ),
      );

      // Scenario 3
      await tester.pumpWidget(buildScenario3(reverseHorizontal: true));
      expect(
        find.byType(TableViewport),
        paints
          // Row decorations
          ..rect(
            rect: const Rect.fromLTRB(600.0, 0.0, 800.0, 200.0), // M(0,0)
            color: const Color(0xFF2196F3),
          )
          ..rect(
            // Rest of the unmerged first row
            rect: const Rect.fromLTRB(400.0, 0.0, 600.0, 100.0),
            color: const Color(0xFF2196F3),
          )
          // Column decorations
          ..rect(
            rect: const Rect.fromLTRB(600.0, 0.0, 800.0, 200.0), // M(0,0)
            color: const Color(0xff4caf50),
          )
          ..rect(
            // Rest of the first column
            rect: const Rect.fromLTRB(700.0, 200.0, 800.0, 300.0),
            color: const Color(0xff4caf50),
          )
          ..rect(
            rect: const Rect.fromLTRB(400.0, 0.0, 500.0, 100.0), // Last column
            color: const Color(0xff4caf50),
          ),
      );
    });

    testWidgets('Vertical main axis, both reversed', (WidgetTester tester) async {
      // Scenario 1
      await tester.pumpWidget(buildScenario1(reverseHorizontal: true, reverseVertical: true));
      expect(
        find.byType(TableViewport),
        paints
          // Top row decorations
          ..rect(
            rect: const Rect.fromLTRB(700.0, 400.0, 800.0, 600.0), // M(0,0)
            color: const Color(0xFF2196F3),
          )
          ..rect(
            // Rest of the unmerged first row
            rect: const Rect.fromLTRB(500.0, 500.0, 700.0, 600.0),
            color: const Color(0xFF2196F3),
          )
          // Bottom row decoration, does not extend into last column
          ..rect(
            rect: const Rect.fromLTRB(600.0, 200.0, 800.0, 300.0),
            color: const Color(0xff4caf50),
          ),
      );

      // Scenario 2
      await tester.pumpWidget(buildScenario2(reverseHorizontal: true, reverseVertical: true));
      expect(
        find.byType(TableViewport),
        paints
          // First column decorations
          ..rect(
            rect: const Rect.fromLTRB(600.0, 500.0, 800.0, 600.0), // M(0,0)
            color: const Color(0xFF2196F3),
          )
          ..rect(
            // Rest of the unmerged first column
            rect: const Rect.fromLTRB(700.0, 300.0, 800.0, 500.0),
            color: const Color(0xFF2196F3),
          )
          // Third column decorations, does not extend into last column
          ..rect(
            // Unmerged section
            rect: const Rect.fromLTRB(500.0, 500.0, 600.0, 600.0),
            color: const Color(0xff4caf50),
          )
          ..rect(
            rect: const Rect.fromLTRB(400.0, 300.0, 600.0, 400.0), // M(2,2)
            color: const Color(0xff4caf50),
          ),
      );

      // Scenario 3
      await tester.pumpWidget(buildScenario3(reverseHorizontal: true, reverseVertical: true));
      expect(
        find.byType(TableViewport),
        paints
          // Row decorations
          ..rect(
            rect: const Rect.fromLTRB(600.0, 400.0, 800.0, 600.0), // M(0,0)
            color: const Color(0xFF2196F3),
          )
          ..rect(
            // Rest of the unmerged first row
            rect: const Rect.fromLTRB(400.0, 500.0, 600.0, 600.0),
            color: const Color(0xFF2196F3),
          )
          // Column decorations
          ..rect(
            rect: const Rect.fromLTRB(600.0, 400.0, 800.0, 600.0), // M(0,0)
            color: const Color(0xff4caf50),
          )
          ..rect(
            // Rest of the first column
            rect: const Rect.fromLTRB(700.0, 300.0, 800.0, 400.0),
            color: const Color(0xff4caf50),
          )
          ..rect(
            // Last column
            rect: const Rect.fromLTRB(400.0, 500.0, 500.0, 600.0),
            color: const Color(0xff4caf50),
          ),
      );
    });

    testWidgets('Horizontal main axis, natural scroll directions', (WidgetTester tester) async {
      // Scenarios 1 & 2 do not mix column and row decorations, so main axis
      // does not affect them.

      // Scenario 3
      await tester.pumpWidget(buildScenario3(mainAxis: Axis.horizontal));
      expect(
        find.byType(TableViewport),
        paints
          // Column decorations
          ..rect(
            rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0), // M(0,0)
            color: const Color(0xff4caf50),
          )
          ..rect(
            // Rest of the first column
            rect: const Rect.fromLTRB(0.0, 200.0, 100.0, 300.0),
            color: const Color(0xff4caf50),
          )
          ..rect(
            rect: const Rect.fromLTRB(300.0, 0.0, 400.0, 100.0), // Last column
            color: const Color(0xff4caf50),
          )
          // Row decorations
          ..rect(
            rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0), // M(0,0)
            color: const Color(0xFF2196F3),
          )
          ..rect(
            // Rest of the unmerged first row
            rect: const Rect.fromLTRB(200.0, 0.0, 400.0, 100.0),
            color: const Color(0xFF2196F3),
          ),
      );
    });

    testWidgets('Horizontal main axis, vertical reversed', (WidgetTester tester) async {
      // Scenarios 1 & 2 do not mix column and row decorations, so main axis
      // does not affect them.

      // Scenario 3
      await tester.pumpWidget(buildScenario3(reverseVertical: true, mainAxis: Axis.horizontal));
      expect(
        find.byType(TableViewport),
        paints
          // Column decorations
          ..rect(
            rect: const Rect.fromLTRB(0.0, 400.0, 200.0, 600.0), // M(0,0)
            color: const Color(0xff4caf50),
          )
          ..rect(
            // Rest of the first column
            rect: const Rect.fromLTRB(0.0, 300.0, 100.0, 400.0),
            color: const Color(0xff4caf50),
          )
          ..rect(
            // Last column
            rect: const Rect.fromLTRB(300.0, 500.0, 400.0, 600.0),
            color: const Color(0xff4caf50),
          )
          // Row decorations
          ..rect(
            rect: const Rect.fromLTRB(0.0, 400.0, 200.0, 600.0), // M(0,0)
            color: const Color(0xFF2196F3),
          )
          ..rect(
            // Rest of the unmerged first row
            rect: const Rect.fromLTRB(200.0, 500.0, 400.0, 600.0),
            color: const Color(0xFF2196F3),
          ),
      );
    });

    testWidgets('Horizontal main axis, horizontal reversed', (WidgetTester tester) async {
      // Scenarios 1 & 2 do not mix column and row decorations, so main axis
      // does not affect them.

      // Scenario 3
      await tester.pumpWidget(buildScenario3(reverseHorizontal: true, mainAxis: Axis.horizontal));
      expect(
        find.byType(TableViewport),
        paints
          // Column decorations
          ..rect(
            rect: const Rect.fromLTRB(600.0, 0.0, 800.0, 200.0), // M(0,0)
            color: const Color(0xff4caf50),
          )
          ..rect(
            // Rest of the first column
            rect: const Rect.fromLTRB(700.0, 200.0, 800.0, 300.0),
            color: const Color(0xff4caf50),
          )
          ..rect(
            rect: const Rect.fromLTRB(400.0, 0.0, 500.0, 100.0), // Last column
            color: const Color(0xff4caf50),
          )
          // Row decorations
          ..rect(
            rect: const Rect.fromLTRB(600.0, 0.0, 800.0, 200.0), // M(0,0)
            color: const Color(0xFF2196F3),
          )
          ..rect(
            // Rest of the unmerged first row
            rect: const Rect.fromLTRB(400.0, 0.0, 600.0, 100.0),
            color: const Color(0xFF2196F3),
          ),
      );
    });

    testWidgets('Horizontal main axis, both reversed', (WidgetTester tester) async {
      // Scenarios 1 & 2 do not mix column and row decorations, so main axis
      // does not affect them.

      // Scenario 3
      await tester.pumpWidget(
        buildScenario3(reverseHorizontal: true, reverseVertical: true, mainAxis: Axis.horizontal),
      );
      expect(
        find.byType(TableViewport),
        paints
          // Column decorations
          ..rect(
            rect: const Rect.fromLTRB(600.0, 400.0, 800.0, 600.0), // M(0,0)
            color: const Color(0xff4caf50),
          )
          ..rect(
            // Rest of the first column
            rect: const Rect.fromLTRB(700.0, 300.0, 800.0, 400.0),
            color: const Color(0xff4caf50),
          )
          ..rect(
            rect: const Rect.fromLTRB(400.0, 500.0, 500.0, 600.0), // Last column
            color: const Color(0xff4caf50),
          )
          // Row decorations
          ..rect(
            rect: const Rect.fromLTRB(600.0, 400.0, 800.0, 600.0), // M(0,0)
            color: const Color(0xFF2196F3),
          )
          ..rect(
            // Rest of the unmerged first row
            rect: const Rect.fromLTRB(400.0, 500.0, 600.0, 600.0),
            color: const Color(0xFF2196F3),
          ),
      );
    });
  });

  testWidgets('merged cells account for row/column padding', (WidgetTester tester) async {
    // Leading padding on the leading cell, and trailing padding on the
    // trailing cell should be excluded. Interim leading/trailing
    // paddings are consumed by the merged cell.
    // Example: This is one whole cell spanning 2 merged columns.
    // l indicates leading padding, t trailing padding
    // +---------------------------------------------------------+
    // |  l  |  column extent  |  t  |  l  | column extent |  t  |
    // +---------------------------------------------------------+
    //       | <--------- extent of merged cell ---------> |

    // Merged Row
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: TableView.builder(
          rowCount: 2,
          columnCount: 1,
          cellBuilder: (_, _) {
            return const TableViewCell(rowMergeStart: 0, rowMergeSpan: 2, child: Text('M(0,0)'));
          },
          columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100.0)),
          rowBuilder: (_) {
            return const TableSpan(
              extent: FixedTableSpanExtent(100.0),
              padding: TableSpanPadding(leading: 10.0, trailing: 15.0),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('M(0,0)')), const Offset(0.0, 10.0));
    expect(tester.getSize(find.text('M(0,0)')), const Size(100.0, 225.0));

    // Merged Column
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: TableView.builder(
          rowCount: 1,
          columnCount: 2,
          cellBuilder: (_, _) {
            return const TableViewCell(
              columnMergeStart: 0,
              columnMergeSpan: 2,
              child: Text('M(0,0)'),
            );
          },
          rowBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100.0)),
          columnBuilder: (_) {
            return const TableSpan(
              extent: FixedTableSpanExtent(100.0),
              padding: TableSpanPadding(leading: 10.0, trailing: 15.0),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('M(0,0)')), const Offset(10.0, 0));
    expect(tester.getSize(find.text('M(0,0)')), const Size(225.0, 100.0));

    // Merged Square
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: TableView.builder(
          rowCount: 2,
          columnCount: 2,
          cellBuilder: (_, _) {
            return const TableViewCell(
              rowMergeStart: 0,
              rowMergeSpan: 2,
              columnMergeStart: 0,
              columnMergeSpan: 2,
              child: Text('M(0,0)'),
            );
          },
          columnBuilder: (_) {
            return const TableSpan(
              extent: FixedTableSpanExtent(100.0),
              padding: TableSpanPadding(leading: 10.0, trailing: 15.0),
            );
          },
          rowBuilder: (_) {
            return const TableSpan(
              extent: FixedTableSpanExtent(100.0),
              padding: TableSpanPadding(leading: 10.0, trailing: 15.0),
            );
          },
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('M(0,0)')), const Offset(10.0, 10.0));
    expect(tester.getSize(find.text('M(0,0)')), const Size(225.0, 225.0));
  });

  group('Interactive states and animations (hover, press, ripple)', () {
    testWidgets('TableSpanDecoration updates on hover and press without rebuilding delegate', (
      WidgetTester tester,
    ) async {
      var rowBuildCount = 0;
      final rowColor = WidgetStateColor.resolveWith((Set<WidgetState> states) {
        if (states.contains(WidgetState.pressed)) {
          return const Color(0xFF00FF00);
        }
        if (states.contains(WidgetState.hovered)) {
          return const Color(0xFF0000FF);
        }
        return const Color(0xFFFF0000);
      });

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: TableView.builder(
            rowCount: 2,
            columnCount: 2,
            columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100.0)),
            rowBuilder: (int index) {
              rowBuildCount++;
              return TableSpan(
                extent: const FixedTableSpanExtent(100.0),
                backgroundDecoration: TableSpanDecoration(color: rowColor),
              );
            },
            cellBuilder: (_, TableVicinity vicinity) {
              return TableViewCell(child: Text('R${vicinity.row}:C${vicinity.column}'));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();
      final initialBuildCount = rowBuildCount;

      expect(
        find.byType(TableViewport),
        paints
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 100.0), color: const Color(0xFFFF0000))
          ..rect(
            rect: const Rect.fromLTRB(0.0, 100.0, 200.0, 200.0),
            color: const Color(0xFFFF0000),
          ),
      );

      // Hover over row 0.
      final TestGesture mouseGesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouseGesture.addPointer(location: const Offset(50.0, 50.0));
      await tester.pump();
      expect(rowBuildCount, initialBuildCount);
      expect(
        find.byType(TableViewport),
        paints
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 100.0), color: const Color(0xFF0000FF))
          ..rect(
            rect: const Rect.fromLTRB(0.0, 100.0, 200.0, 200.0),
            color: const Color(0xFFFF0000),
          ),
      );

      // Press on row 0.
      await mouseGesture.down(const Offset(50.0, 50.0));
      await tester.pump();
      expect(rowBuildCount, initialBuildCount);
      expect(
        find.byType(TableViewport),
        paints
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 100.0), color: const Color(0xFF00FF00))
          ..rect(
            rect: const Rect.fromLTRB(0.0, 100.0, 200.0, 200.0),
            color: const Color(0xFFFF0000),
          ),
      );

      // Release press on row 0 (still hovered).
      await mouseGesture.up();
      await tester.pump();
      expect(
        find.byType(TableViewport),
        paints
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 100.0), color: const Color(0xFF0000FF))
          ..rect(
            rect: const Rect.fromLTRB(0.0, 100.0, 200.0, 200.0),
            color: const Color(0xFFFF0000),
          ),
      );

      // Move to row 1.
      await mouseGesture.moveTo(const Offset(50.0, 150.0));
      await tester.pump();
      expect(
        find.byType(TableViewport),
        paints
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 100.0), color: const Color(0xFFFF0000))
          ..rect(
            rect: const Rect.fromLTRB(0.0, 100.0, 200.0, 200.0),
            color: const Color(0xFF0000FF),
          ),
      );

      await mouseGesture.removePointer();
    });

    testWidgets('TableSpanDecoration animates hover state transitions with animationStyle', (
      WidgetTester tester,
    ) async {
      final rowColor = WidgetStateColor.resolveWith((Set<WidgetState> states) {
        if (states.contains(WidgetState.hovered)) {
          return const Color(0xFF0000FF);
        }
        return const Color(0xFFFF0000);
      });
      final foregroundColor = WidgetStateColor.resolveWith((Set<WidgetState> states) {
        if (states.contains(WidgetState.hovered)) {
          return const Color(0xFF00FF00);
        }
        return const Color(0xFF000000);
      });

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: TableView.builder(
            rowCount: 1,
            columnCount: 1,
            columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(200.0)),
            rowBuilder: (_) => TableSpan(
              extent: const FixedTableSpanExtent(100.0),
              backgroundDecoration: TableSpanDecoration(
                color: rowColor,
                animationStyle: const AnimationStyle(
                  duration: Duration(milliseconds: 200),
                  curve: Curves.linear,
                ),
              ),
              foregroundDecoration: TableSpanDecoration(
                color: foregroundColor,
                animationStyle: const AnimationStyle(
                  duration: Duration(milliseconds: 200),
                  curve: Curves.easeIn,
                ),
              ),
            ),
            cellBuilder: (_, _) => const TableViewCell(child: SizedBox.expand()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final TestGesture mouseGesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouseGesture.addPointer(location: const Offset(50.0, 50.0));
      await tester.pump(); // Start of animation (t = 0ms).
      await tester.pump(const Duration(milliseconds: 100)); // Halfway (t = 100ms).

      final Color expectedBgMidColor = Color.lerp(
        const Color(0xFFFF0000),
        const Color(0xFF0000FF),
        0.5,
      )!;
      final Color expectedFgMidColor = Color.lerp(
        const Color(0xFF000000),
        const Color(0xFF00FF00),
        Curves.easeIn.transform(0.5),
      )!;
      expect(
        find.byType(TableViewport),
        paints
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 100.0), color: expectedBgMidColor)
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 100.0), color: expectedFgMidColor),
      );

      await tester.pumpAndSettle();
      expect(
        find.byType(TableViewport),
        paints
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 100.0), color: const Color(0xFF0000FF))
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 100.0), color: const Color(0xFF00FF00)),
      );

      await mouseGesture.removePointer();
    });

    testWidgets('TableSpanDecoration paints tap ripple across pinned and unpinned columns', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: TableView.builder(
            rowCount: 1,
            columnCount: 2,
            pinnedColumnCount: 1,
            columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100.0)),
            rowBuilder: (_) => const TableSpan(
              extent: FixedTableSpanExtent(100.0),
              backgroundDecoration: TableSpanDecoration(
                color: Color(0xFFFFFFFF),
                splashColor: Color(0x802196F3),
                splashAnimationStyle: AnimationStyle(
                  duration: Duration(milliseconds: 200),
                  curve: Curves.linear,
                ),
              ),
            ),
            cellBuilder: (_, TableVicinity vicinity) {
              return TableViewCell(child: Text('R${vicinity.row}:C${vicinity.column}'));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      const tapPosition = Offset(150.0, 50.0);
      await tester.tapAt(tapPosition);
      await tester.pump(); // Start of ripple (t = 0ms).
      await tester.pump(const Duration(milliseconds: 100)); // Halfway (t = 100ms).

      // The ripple is bounded by the visible row rect (200x100), so its maximum
      // radius is the distance from tapPosition to the farthest corner (0, 0).
      final double expectedRadius = tapPosition.distance / 2;
      expect(
        find.byType(TableViewport),
        paints
          ..rect(
            rect: const Rect.fromLTRB(100.0, 0.0, 200.0, 100.0),
            color: const Color(0xFFFFFFFF),
          )
          ..circle(x: tapPosition.dx, y: tapPosition.dy, radius: expectedRadius)
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 100.0, 100.0), color: const Color(0xFFFFFFFF))
          ..circle(x: tapPosition.dx, y: tapPosition.dy, radius: expectedRadius),
      );

      await tester.pumpAndSettle();
    });

    testWidgets('TableSpanDecoration tap ripple scrolls with span when viewport scrolls', (
      WidgetTester tester,
    ) async {
      final verticalController = ScrollController();
      addTearDown(verticalController.dispose);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: TableView.builder(
            verticalDetails: ScrollableDetails.vertical(controller: verticalController),
            rowCount: 10,
            columnCount: 1,
            columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(200.0)),
            rowBuilder: (int index) => TableSpan(
              extent: const FixedTableSpanExtent(100.0),
              backgroundDecoration: index == 0
                  ? const TableSpanDecoration(
                      color: Color(0xFFFFFFFF),
                      splashColor: Color(0x802196F3),
                      splashAnimationStyle: AnimationStyle(
                        duration: Duration(milliseconds: 200),
                        curve: Curves.linear,
                      ),
                    )
                  : null,
            ),
            cellBuilder: (_, TableVicinity vicinity) {
              return TableViewCell(child: Text('R${vicinity.row}:C${vicinity.column}'));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      const tapPosition = Offset(100.0, 50.0);
      await tester.tapAt(tapPosition);
      await tester.pump(); // Start of ripple (t = 0ms).

      // Scroll down by 20 pixels while the ripple is animating.
      verticalController.jumpTo(20.0);
      await tester.pump(const Duration(milliseconds: 100)); // Halfway (t = 100ms).

      // Row 0 shifted up by 20px, so the ripple center should also shift from (100, 50) to (100, 30).
      final double expectedRadius = tapPosition.distance / 2;
      expect(
        find.byType(TableViewport),
        paints
          ..rect(rect: const Rect.fromLTRB(0.0, -20.0, 200.0, 80.0), color: const Color(0xFFFFFFFF))
          ..circle(x: 100.0, y: 30.0, radius: expectedRadius),
      );

      await tester.pumpAndSettle();
    });

    testWidgets('TableSpanDecoration tap ripple scrolls with span when viewport scrolls', (
      WidgetTester tester,
    ) async {
      final verticalController = ScrollController();
      addTearDown(verticalController.dispose);

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: TableView.builder(
            verticalDetails: ScrollableDetails.vertical(controller: verticalController),
            rowCount: 10,
            columnCount: 1,
            columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(200.0)),
            rowBuilder: (int index) => TableSpan(
              extent: const FixedTableSpanExtent(100.0),
              backgroundDecoration: index == 0
                  ? const TableSpanDecoration(
                      color: Color(0xFFFFFFFF),
                      splashColor: Color(0x802196F3),
                      splashAnimationStyle: AnimationStyle(
                        duration: Duration(milliseconds: 200),
                        curve: Curves.linear,
                      ),
                    )
                  : null,
            ),
            cellBuilder: (_, TableVicinity vicinity) {
              return TableViewCell(child: Text('R${vicinity.row}:C${vicinity.column}'));
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      const tapPosition = Offset(100.0, 50.0);
      await tester.tapAt(tapPosition);
      await tester.pump(); // Start of ripple (t = 0ms).

      // Scroll down by 20 pixels while the ripple is animating.
      verticalController.jumpTo(20.0);
      await tester.pump(const Duration(milliseconds: 100)); // Halfway (t = 100ms).

      // Row 0 shifted up by 20px, so the ripple center should also shift from (100, 50) to (100, 30).
      final double expectedRadius = tapPosition.distance / 2;
      expect(
        find.byType(TableViewport),
        paints
          ..rect(rect: const Rect.fromLTRB(0.0, -20.0, 200.0, 80.0), color: const Color(0xFFFFFFFF))
          ..circle(x: 100.0, y: 30.0, radius: expectedRadius),
      );

      await tester.pumpAndSettle();
    });

    testWidgets('TableSpan clears hovered state when updated to non-interactive decoration', (
      WidgetTester tester,
    ) async {
      final interactiveColor = WidgetStateColor.resolveWith((Set<WidgetState> states) {
        if (states.contains(WidgetState.hovered)) {
          return const Color(0xFF0000FF);
        }
        return const Color(0xFFFF0000);
      });

      var isInteractive = false;
      late StateSetter setTableState;

      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: StatefulBuilder(
            builder: (BuildContext context, StateSetter setState) {
              setTableState = setState;
              return TableView.builder(
                rowCount: 1,
                columnCount: 1,
                columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(200.0)),
                rowBuilder: (_) => TableSpan(
                  extent: const FixedTableSpanExtent(100.0),
                  onEnter: (_) {},
                  backgroundDecoration: TableSpanDecoration(
                    color: isInteractive ? interactiveColor : const Color(0xFFFF0000),
                  ),
                ),
                cellBuilder: (_, _) => const TableViewCell(child: SizedBox.expand()),
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Hover and exit row 0 while non-interactive (with onEnter set and onExit null).
      final TestGesture mouseGesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouseGesture.addPointer(location: const Offset(50.0, 50.0));
      await tester.pump();
      await mouseGesture.moveTo(const Offset(50.0, 250.0));
      await tester.pump();

      // Enable interactive decoration while mouse is outside row 0;
      // row 0 must not retain a stale hovered state from onEnter without onExit.
      setTableState(() {
        isInteractive = true;
      });
      await tester.pump();
      expect(
        find.byType(TableViewport),
        paints
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 100.0), color: const Color(0xFFFF0000)),
      );

      // Hover over row 0 while interactive.
      await mouseGesture.moveTo(const Offset(50.0, 50.0));
      await tester.pump();
      expect(
        find.byType(TableViewport),
        paints
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 100.0), color: const Color(0xFF0000FF)),
      );

      // Update row 0 to a non-interactive decoration while hovered.
      setTableState(() {
        isInteractive = false;
      });
      await tester.pump();

      // Move mouse outside row 0 while it is non-interactive.
      await mouseGesture.moveTo(const Offset(50.0, 250.0));
      await tester.pump();

      // Re-enable interactive decoration while mouse is outside row 0;
      // row 0 must not retain a stale hovered state.
      setTableState(() {
        isInteractive = true;
      });
      await tester.pump();
      expect(
        find.byType(TableViewport),
        paints
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 100.0), color: const Color(0xFFFF0000)),
      );

      await mouseGesture.removePointer();
    });
  });
}

class TestCanvas implements Canvas {
  final List<Invocation> noSuchMethodInvocations = <Invocation>[];
  late Rect rect;
  late Paint paint;

  @override
  void drawRect(Rect rect, Paint paint) {
    this.rect = rect;
    this.paint = paint;
  }

  @override
  void noSuchMethod(Invocation invocation) {
    noSuchMethodInvocations.add(invocation);
  }
}

class TestTableSpanBorder extends TableSpanBorder {
  TestTableSpanBorder({super.leading});
  TableSpanDecorationPaintDetails? details;
  BorderRadius? radius;
  @override
  void paint(TableSpanDecorationPaintDetails details, BorderRadius? radius) {
    this.details = details;
    this.radius = radius;
  }
}
