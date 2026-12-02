// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:leak_tracker_flutter_testing/leak_tracker_flutter_testing.dart';
import 'package:two_dimensional_scrollables/two_dimensional_scrollables.dart';

const TableSpan span = TableSpan(extent: FixedTableSpanExtent(100));
const TableViewCell cell = TableViewCell(child: SizedBox.shrink());

TableSpan getTappableSpan(int index, VoidCallback callback) {
  return TableSpan(
    extent: const FixedTableSpanExtent(100),
    recognizerFactories: <Type, GestureRecognizerFactory>{
      TapGestureRecognizer: GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
        () => TapGestureRecognizer(),
        (TapGestureRecognizer t) => t.onTap = () => callback(),
      ),
    },
  );
}

TableSpan getMouseTrackingSpan(
  int index, {
  PointerEnterEventListener? onEnter,
  PointerExitEventListener? onExit,
}) {
  return TableSpan(
    extent: const FixedTableSpanExtent(100),
    onEnter: onEnter,
    onExit: onExit,
    cursor: SystemMouseCursors.cell,
  );
}

// Counts how many times a span's decoration is painted, keyed by span index.
class CountingSpanDecoration extends TableSpanDecoration {
  const CountingSpanDecoration({required this.index, required this.paintCounts});

  final int index;
  final Map<int, int> paintCounts;

  @override
  void paint(TableSpanDecorationPaintDetails details) {
    paintCounts.update(index, (int count) => count + 1, ifAbsent: () => 1);
    super.paint(details);
  }
}

void main() {
  group('TableView.builder', () {
    testWidgets('creates correct delegate', (WidgetTester tester) async {
      final widget = TableView.builder(
        columnCount: 3,
        rowCount: 2,
        rowBuilder: (_) => span,
        columnBuilder: (_) => span,
        cellBuilder: (_, _) => cell,
      );

      await tester.pumpWidget(widget);

      final TwoDimensionalScrollView tableView = tester.widget<TwoDimensionalScrollView>(
        find.byWidgetPredicate((widget) => widget is TwoDimensionalScrollView),
      );

      final delegate = tableView.delegate as TableCellBuilderDelegate;
      expect(delegate.pinnedRowCount, 0);
      expect(delegate.pinnedRowCount, 0);
      expect(delegate.rowCount, 2);
      expect(delegate.columnCount, 3);
      expect(delegate.buildColumn(0), span);
      expect(delegate.buildRow(0), span);
      expect(delegate.builder(_NullBuildContext(), TableVicinity.zero), cell);
    });

    test('asserts correct counts', () {
      TableView? tableView;
      expect(
        () {
          tableView = TableView.builder(
            cellBuilder: (_, _) => cell,
            columnBuilder: (_) => span,
            rowBuilder: (_) => span,
            columnCount: 1,
            rowCount: 1,
            pinnedColumnCount: -1, // asserts
          );
        },
        throwsA(
          isA<AssertionError>().having(
            (AssertionError error) => error.toString(),
            'description',
            contains('pinnedColumnCount >= 0'),
          ),
        ),
      );
      expect(
        () {
          tableView = TableView.builder(
            cellBuilder: (_, _) => cell,
            columnBuilder: (_) => span,
            rowBuilder: (_) => span,
            columnCount: 1,
            rowCount: 1,
            pinnedRowCount: -1, // asserts
          );
        },
        throwsA(
          isA<AssertionError>().having(
            (AssertionError error) => error.toString(),
            'description',
            contains('pinnedRowCount >= 0'),
          ),
        ),
      );
      expect(
        () {
          tableView = TableView.builder(
            cellBuilder: (_, _) => cell,
            columnBuilder: (_) => span,
            rowBuilder: (_) => span,
            columnCount: 1,
            rowCount: -1, // asserts
          );
        },
        throwsA(
          isA<AssertionError>().having(
            (AssertionError error) => error.toString(),
            'description',
            contains('rowCount >= 0'),
          ),
        ),
      );
      expect(
        () {
          tableView = TableView.builder(
            cellBuilder: (_, _) => cell,
            columnBuilder: (_) => span,
            rowBuilder: (_) => span,
            columnCount: -1, // asserts
            rowCount: 1,
          );
        },
        throwsA(
          isA<AssertionError>().having(
            (AssertionError error) => error.toString(),
            'description',
            contains('columnCount >= 0'),
          ),
        ),
      );
      expect(
        () {
          tableView = TableView.builder(
            cellBuilder: (_, _) => cell,
            columnBuilder: (_) => span,
            rowBuilder: (_) => span,
            columnCount: 1,
            pinnedColumnCount: 2, // asserts
            rowCount: 1,
          );
        },
        throwsA(
          isA<AssertionError>().having(
            (AssertionError error) => error.toString(),
            'description',
            contains('columnCount >= pinnedColumnCount'),
          ),
        ),
      );
      expect(
        () {
          tableView = TableView.builder(
            cellBuilder: (_, _) => cell,
            columnBuilder: (_) => span,
            rowBuilder: (_) => span,
            columnCount: 1,
            pinnedRowCount: 2, // asserts
            rowCount: 1,
          );
        },
        throwsA(
          isA<AssertionError>().having(
            (AssertionError error) => error.toString(),
            'description',
            contains('rowCount >= pinnedRowCount'),
          ),
        ),
      );
      expect(tableView, isNull);
    });

    group('Infinite spans - ', () {
      late ScrollController verticalController;
      late ScrollController horizontalController;
      const largeSpan = TableSpan(extent: FixedTableSpanExtent(200));

      setUp(() {
        verticalController = ScrollController();
        horizontalController = ScrollController();
      });

      tearDown(() {
        verticalController.dispose();
        horizontalController.dispose();
      });

      TableView getTableView({
        int? columnCount,
        int? rowCount,
        TableSpanBuilder? columnBuilder,
        TableSpanBuilder? rowBuilder,
        TableViewCellBuilder? cellBuilder,
        int pinnedColumnCount = 0,
        int pinnedRowCount = 0,
      }) {
        return TableView.builder(
          // Pin scrollCacheExtent so assertions do not depend on the framework default.
          scrollCacheExtent: const ScrollCacheExtent.pixels(250.0),
          verticalDetails: ScrollableDetails.vertical(controller: verticalController),
          horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
          columnCount: columnCount,
          pinnedColumnCount: pinnedColumnCount,
          columnBuilder: columnBuilder ?? (_) => largeSpan,
          rowCount: rowCount,
          pinnedRowCount: pinnedRowCount,
          rowBuilder: rowBuilder ?? (_) => largeSpan,
          cellBuilder:
              cellBuilder ??
              (_, TableVicinity vicinity) {
                return TableViewCell(child: Text('R${vicinity.row}:C${vicinity.column}'));
              },
        );
      }

      testWidgets('infinite rows, columns are finite', (WidgetTester tester) async {
        // Nothing pinned ---
        await tester.pumpWidget(MaterialApp(home: getTableView(columnCount: 10)));
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C4')),
          const Rect.fromLTRB(800.0, 800.0, 1000.0, 1000.0),
        );
        // No rows laid out beyond row 4.
        expect(find.text('R5:C0'), findsNothing);
        // Change the vertical scroll offset, validate more rows were populated.
        verticalController.jumpTo(1000.0);
        await tester.pump();
        expect(verticalController.position.pixels, 1000.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R5:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R5:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R9:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R9:C4')),
          const Rect.fromLTRB(800.0, 800.0, 1000.0, 1000.0),
        );
        // No rows laid out before row 5, or after row 9.
        expect(find.text('R0:C0'), findsNothing);
        expect(find.text('R10:C0'), findsNothing);

        await tester.pumpWidget(Container());

        // Pinned columns ---
        await tester.pumpWidget(
          MaterialApp(home: getTableView(columnCount: 10, pinnedColumnCount: 1)),
        );
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C4')),
          const Rect.fromLTRB(800.0, 800.0, 1000.0, 1000.0),
        );
        // No rows laid out beyond row 4.
        expect(find.text('R5:C0'), findsNothing);
        // Change the vertical scroll offset, validate more rows were populated.
        verticalController.jumpTo(1000.0);
        await tester.pump();
        expect(verticalController.position.pixels, 1000.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R5:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R5:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R9:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R9:C4')),
          const Rect.fromLTRB(800.0, 800.0, 1000.0, 1000.0),
        );
        // No rows laid out before row 5, or after row 9.
        expect(find.text('R0:C0'), findsNothing);
        expect(find.text('R10:C0'), findsNothing);

        await tester.pumpWidget(Container());

        // Pinned rows ---
        await tester.pumpWidget(
          MaterialApp(home: getTableView(columnCount: 10, pinnedRowCount: 1)),
        );
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C4')),
          const Rect.fromLTRB(800.0, 800.0, 1000.0, 1000.0),
        );
        // No rows laid out beyond row 4.
        expect(find.text('R5:C0'), findsNothing);
        // Change the vertical scroll offset, validate more rows were populated.
        verticalController.jumpTo(1000.0);
        await tester.pump();
        expect(verticalController.position.pixels, 1000.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R5:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R5:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R9:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R9:C4')),
          const Rect.fromLTRB(800.0, 800.0, 1000.0, 1000.0),
        );
        // No rows laid out before row 5, or after row 9, except for pinned row
        // 0.
        expect(find.text('R0:C0'), findsOneWidget);
        expect(find.text('R1:C0'), findsNothing);
        expect(find.text('R10:C0'), findsNothing);

        await tester.pumpWidget(Container());

        // Pinned columns and rows ---
        await tester.pumpWidget(
          MaterialApp(home: getTableView(columnCount: 10, pinnedColumnCount: 1, pinnedRowCount: 1)),
        );
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C4')),
          const Rect.fromLTRB(800.0, 800.0, 1000.0, 1000.0),
        );
        // No rows laid out beyond row 4.
        expect(find.text('R5:C0'), findsNothing);
        // Change the vertical scroll offset, validate more rows were populated.
        verticalController.jumpTo(1000.0);
        await tester.pump();
        expect(verticalController.position.pixels, 1000.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R5:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R5:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R9:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R9:C4')),
          const Rect.fromLTRB(800.0, 800.0, 1000.0, 1000.0),
        );
        // No rows laid out before row 5, or after row 9, except for pinned row
        // 0.
        expect(find.text('R0:C0'), findsOneWidget);
        expect(find.text('R1:C0'), findsNothing);
        expect(find.text('R10:C0'), findsNothing);
      });

      testWidgets('infinite columns, rows are finite', (WidgetTester tester) async {
        // Nothing pinned ---
        await tester.pumpWidget(MaterialApp(home: getTableView(rowCount: 10)));
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, 1400.0);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C5'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C5')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out beyond column 5.
        expect(find.text('R0:C6'), findsNothing);
        // Change the horizontal scroll offset, validate more columns were
        // populated.
        horizontalController.jumpTo(1200.0);
        await tester.pump();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 1200.0);
        expect(verticalController.position.maxScrollExtent, 1400.0);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C6'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C6')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C11'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C11')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out before column 4, or after column 11.
        expect(find.text('R0:C3'), findsNothing); // Not laid out
        expect(find.text('R0:C4'), findsOneWidget); // leading cache extent
        expect(find.text('R0:C11'), findsOneWidget); // trailing cache extent
        expect(find.text('R0:C12'), findsNothing); // Not laid out

        await tester.pumpWidget(Container());

        // Pinned columns ---
        await tester.pumpWidget(
          MaterialApp(home: getTableView(rowCount: 10, pinnedColumnCount: 1)),
        );
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, 1400.0);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C5'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C5')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out beyond column 5.
        expect(find.text('R0:C6'), findsNothing);
        // Change the horizontal scroll offset, validate more columns were
        // populated.
        horizontalController.jumpTo(1200.0);
        await tester.pump();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 1200.0);
        expect(verticalController.position.maxScrollExtent, 1400.0);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C6'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C6')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C11'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C11')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out before column 5, or after column 12, except for
        // pinned column.
        expect(find.text('R0:C0'), findsOneWidget);
        expect(find.text('R0:C4'), findsNothing);
        expect(find.text('R0:C12'), findsNothing);

        await tester.pumpWidget(Container());

        // Pinned rows ---
        await tester.pumpWidget(MaterialApp(home: getTableView(rowCount: 10, pinnedRowCount: 1)));
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, 1400.0);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C5'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C5')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out beyond column 5.
        expect(find.text('R0:C6'), findsNothing);
        // Change the horizontal scroll offset, validate more columns were
        // populated.
        horizontalController.jumpTo(1200.0);
        await tester.pump();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 1200.0);
        expect(verticalController.position.maxScrollExtent, 1400.0);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C6'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C6')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C11'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C11')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out before column 4, or after column 11.
        expect(find.text('R0:C3'), findsNothing); // Not laid out
        expect(find.text('R0:C4'), findsOneWidget); // leading cache extent
        expect(find.text('R0:C11'), findsOneWidget); // trailing cache extent
        expect(find.text('R0:C12'), findsNothing); // Not laid out

        await tester.pumpWidget(Container());

        // Pinned columns and rows ---
        await tester.pumpWidget(
          MaterialApp(home: getTableView(rowCount: 10, pinnedRowCount: 1, pinnedColumnCount: 1)),
        );
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, 1400.0);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C5'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C5')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out beyond column 5.
        expect(find.text('R0:C6'), findsNothing);
        // Change the horizontal scroll offset, validate more columns were
        // populated.
        horizontalController.jumpTo(1200.0);
        await tester.pump();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 1200.0);
        expect(verticalController.position.maxScrollExtent, 1400.0);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C6'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C6')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C11'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C11')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out before column 5, or after column 12, except for
        // pinned column.
        expect(find.text('R0:C0'), findsOneWidget);
        expect(find.text('R0:C4'), findsNothing);
        expect(find.text('R0:C12'), findsNothing);
      });

      testWidgets('infinite rows & columns', (WidgetTester tester) async {
        // No pinned ---
        await tester.pumpWidget(MaterialApp(home: getTableView()));
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C5'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C5')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out beyond column 5, no rows beyond row 4.
        expect(find.text('R0:C6'), findsNothing);
        expect(find.text('R5:C0'), findsNothing);
        // Change both scroll offsets, validate more columns and rows were
        // populated.
        horizontalController.jumpTo(1200.0);
        verticalController.jumpTo(1000.0);
        await tester.pump();
        expect(verticalController.position.pixels, 1000.0);
        expect(horizontalController.position.pixels, 1200.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R5:C6'), findsOneWidget);
        expect(tester.getRect(find.text('R5:C6')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R9:C11'), findsOneWidget);
        expect(
          tester.getRect(find.text('R9:C11')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No Columns laid out before/after cache extent.
        expect(find.text('R3:C3'), findsNothing);
        expect(find.text('R3:C12'), findsNothing);
        // Columns in the cache extent.
        expect(find.text('R4:C4'), findsOneWidget); // leading
        expect(find.text('R4:C11'), findsOneWidget); // trailing
        // No rows laid out before/after cache extent.
        expect(find.text('R2:C4'), findsNothing);
        expect(find.text('R10:C9'), findsNothing);
        // Rows in the cache extent.
        expect(find.text('R3:C6'), findsOneWidget); // leading
        expect(find.text('R9:C6'), findsOneWidget); // trailing

        await tester.pumpWidget(Container());

        // Pinned columns ---
        await tester.pumpWidget(MaterialApp(home: getTableView(pinnedColumnCount: 1)));
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C5'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C5')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out beyond column 5, no rows beyond row 4.
        expect(find.text('R0:C6'), findsNothing);
        expect(find.text('R5:C0'), findsNothing);
        // Change both scroll offsets, validate more columns and rows were
        // populated.
        horizontalController.jumpTo(1200.0);
        verticalController.jumpTo(1000.0);
        await tester.pump();
        expect(verticalController.position.pixels, 1000.0);
        expect(horizontalController.position.pixels, 1200.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R5:C6'), findsOneWidget);
        expect(tester.getRect(find.text('R5:C6')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R9:C11'), findsOneWidget);
        expect(
          tester.getRect(find.text('R9:C11')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // Pinned column
        expect(find.text('R4:C0'), findsOneWidget);
        // No Columns laid out before/after cache extent.
        expect(find.text('R3:C4'), findsNothing);
        expect(find.text('R3:C12'), findsNothing);
        // Columns in the cache extent.
        expect(find.text('R4:C5'), findsOneWidget); // leading
        expect(find.text('R4:C11'), findsOneWidget); // trailing
        // No rows laid out before/after cache extent.
        expect(find.text('R2:C4'), findsNothing);
        expect(find.text('R10:C9'), findsNothing);
        // Rows in the cache extent.
        expect(find.text('R3:C6'), findsOneWidget); // leading
        expect(find.text('R9:C6'), findsOneWidget); // trailing

        await tester.pumpWidget(Container());

        // Pinned Rows ---
        await tester.pumpWidget(MaterialApp(home: getTableView(pinnedRowCount: 1)));
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C5'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C5')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out beyond column 5, no rows beyond row 4.
        expect(find.text('R0:C6'), findsNothing);
        expect(find.text('R5:C0'), findsNothing);
        // Change both scroll offsets, validate more columns and rows were
        // populated.
        horizontalController.jumpTo(1200.0);
        verticalController.jumpTo(1000.0);
        await tester.pump();
        expect(verticalController.position.pixels, 1000.0);
        expect(horizontalController.position.pixels, 1200.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R5:C6'), findsOneWidget);
        expect(tester.getRect(find.text('R5:C6')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R9:C11'), findsOneWidget);
        expect(
          tester.getRect(find.text('R9:C11')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // Pinned row
        expect(find.text('R0:C4'), findsOneWidget);
        // No Columns laid out before/after cache extent.
        expect(find.text('R4:C3'), findsNothing);
        expect(find.text('R4:C12'), findsNothing);
        // Columns in the cache extent.
        expect(find.text('R4:C4'), findsOneWidget); // leading
        expect(find.text('R4:C11'), findsOneWidget); // trailing
        // No rows laid out before/after cache extent.
        expect(find.text('R3:C4'), findsNothing);
        expect(find.text('R10:C9'), findsNothing);
        // Rows in the cache extent.
        expect(find.text('R4:C6'), findsOneWidget); // leading
        expect(find.text('R9:C6'), findsOneWidget); // trailing

        await tester.pumpWidget(Container());

        // Pinned columns and rows ---
        await tester.pumpWidget(
          MaterialApp(home: getTableView(pinnedRowCount: 1, pinnedColumnCount: 1)),
        );
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C5'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C5')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out beyond column 5, no rows beyond row 4.
        expect(find.text('R0:C6'), findsNothing);
        expect(find.text('R5:C0'), findsNothing);
        // Change both scroll offsets, validate more columns and rows were
        // populated.
        horizontalController.jumpTo(1200.0);
        verticalController.jumpTo(1000.0);
        await tester.pump();
        expect(verticalController.position.pixels, 1000.0);
        expect(horizontalController.position.pixels, 1200.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R5:C6'), findsOneWidget);
        expect(tester.getRect(find.text('R5:C6')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R9:C11'), findsOneWidget);
        expect(
          tester.getRect(find.text('R9:C11')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out before column 5, or after column 12, except for
        // pinned first column.
        expect(find.text('R5:C0'), findsOneWidget);
        expect(find.text('R5:C4'), findsNothing);
        expect(find.text('R5:C12'), findsNothing);
        // No rows laid out before row 4, or after row 9, except for pinned
        // first row.
        expect(find.text('R0:C6'), findsOneWidget);
        expect(find.text('R3:C6'), findsNothing);
        expect(find.text('R10:C6'), findsNothing);
      });

      testWidgets('infinite rows can null terminate', (WidgetTester tester) async {
        // Nothing pinned ---
        var calledOutOfBounds = false;
        await tester.pumpWidget(
          MaterialApp(
            home: getTableView(
              columnCount: 10,
              rowBuilder: (int index) {
                // There will only be 8 rows.
                if (index == 8) {
                  return null;
                }
                if (index > 8) {
                  calledOutOfBounds = true;
                }
                return largeSpan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C4')),
          const Rect.fromLTRB(800.0, 800.0, 1000.0, 1000.0),
        );
        // No rows laid out beyond row 4.
        expect(find.text('R5:C0'), findsNothing);
        // Change the vertical scroll offset, validate more rows were populated.
        // This exceeds the bounds of the scroll view once the rows have been
        // null terminated.
        verticalController.jumpTo(1200.0);
        await tester.pumpAndSettle();
        // Position was corrected.
        expect(verticalController.position.pixels, 1000.0);
        expect(horizontalController.position.pixels, 0.0);
        // After null terminating, the builder was not called further.
        expect(calledOutOfBounds, isFalse);
        // Max scroll extent was updated to reflect reaching the end of the rows
        // after returning null.
        expect(verticalController.position.maxScrollExtent, 1000.0);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R5:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R5:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R7:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R7:C4')),
          const Rect.fromLTRB(800.0, 400.0, 1000.0, 600.0),
        );
        // No rows laid out before row 5, or after row 7.
        expect(find.text('R0:C0'), findsNothing);
        expect(find.text('R8:C0'), findsNothing);

        await tester.pumpWidget(Container());

        // Pinned columns ---
        await tester.pumpWidget(
          MaterialApp(
            home: getTableView(
              columnCount: 10,
              pinnedColumnCount: 1,
              rowBuilder: (int index) {
                // There will only be 8 rows.
                if (index == 8) {
                  return null;
                }
                return largeSpan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C4')),
          const Rect.fromLTRB(800.0, 800.0, 1000.0, 1000.0),
        );
        // No rows laid out beyond row 4.
        expect(find.text('R5:C0'), findsNothing);
        // Change the vertical scroll offset, validate more rows were populated.
        // This exceeds the bounds of the scroll view once the rows have been
        // null terminated.
        verticalController.jumpTo(1200.0);
        await tester.pumpAndSettle();
        // Position was corrected.
        expect(verticalController.position.pixels, 1000.0);
        expect(horizontalController.position.pixels, 0.0);
        // Max scroll extent was updated to reflect reaching the end of the rows
        // after returning null.
        expect(verticalController.position.maxScrollExtent, 1000.0);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R5:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R5:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R7:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R7:C4')),
          const Rect.fromLTRB(800.0, 400.0, 1000.0, 600.0),
        );
        // No rows laid out before row 5, or after row 7.
        expect(find.text('R0:C0'), findsNothing);
        expect(find.text('R8:C0'), findsNothing);

        await tester.pumpWidget(Container());

        // Pinned rows ---
        await tester.pumpWidget(
          MaterialApp(
            home: getTableView(
              columnCount: 10,
              pinnedRowCount: 1,
              rowBuilder: (int index) {
                // There will only be 8 rows.
                if (index == 8) {
                  return null;
                }
                return largeSpan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C4')),
          const Rect.fromLTRB(800.0, 800.0, 1000.0, 1000.0),
        );
        // No rows laid out beyond row 4.
        expect(find.text('R5:C0'), findsNothing);
        // Change the vertical scroll offset, validate more rows were populated.
        // This exceeds the bounds of the scroll view once the rows have been
        // null terminated.
        verticalController.jumpTo(1200.0);
        await tester.pumpAndSettle();
        // Position was corrected.
        expect(verticalController.position.pixels, 1000.0);
        expect(horizontalController.position.pixels, 0.0);
        // Max scroll extent was updated to reflect reaching the end of the rows
        // after returning null.
        expect(verticalController.position.maxScrollExtent, 1000.0);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R5:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R5:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R7:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R7:C4')),
          const Rect.fromLTRB(800.0, 400.0, 1000.0, 600.0),
        );
        // No rows laid out before row 5, or after row 7, except for the first
        // pinned row.
        expect(find.text('R0:C0'), findsOneWidget);
        expect(find.text('R1:C0'), findsNothing);
        expect(find.text('R8:C0'), findsNothing);

        await tester.pumpWidget(Container());

        // Pinned columns and rows ---
        await tester.pumpWidget(
          MaterialApp(
            home: getTableView(
              columnCount: 10,
              pinnedColumnCount: 1,
              pinnedRowCount: 1,
              rowBuilder: (int index) {
                // There will only be 8 rows.
                if (index == 8) {
                  return null;
                }
                return largeSpan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C4')),
          const Rect.fromLTRB(800.0, 800.0, 1000.0, 1000.0),
        );
        // No rows laid out beyond row 4.
        expect(find.text('R5:C0'), findsNothing);
        // Change the vertical scroll offset, validate more rows were populated.
        // This exceeds the bounds of the scroll view once the rows have been
        // null terminated.
        verticalController.jumpTo(1200.0);
        await tester.pumpAndSettle();
        // Position was corrected.
        expect(verticalController.position.pixels, 1000.0);
        expect(horizontalController.position.pixels, 0.0);
        // Max scroll extent was updated to reflect reaching the end of the rows
        // after returning null.
        expect(verticalController.position.maxScrollExtent, 1000.0);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R5:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R5:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R7:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R7:C4')),
          const Rect.fromLTRB(800.0, 400.0, 1000.0, 600.0),
        );
        // No rows laid out before row 5, or after row 7, except for the first
        // pinned row.
        expect(find.text('R0:C0'), findsOneWidget);
        expect(find.text('R1:C0'), findsNothing);
        expect(find.text('R8:C0'), findsNothing);
      });

      testWidgets('Null terminated rows will update', (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: getTableView(
              columnCount: 10,
              rowBuilder: (int index) {
                // There will only be 8 rows.
                if (index == 8) {
                  return null;
                }
                return largeSpan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        // Change the vertical scroll offset, validate more rows were populated.
        // This exceeds the bounds of the scroll view once the rows have been
        // null terminated.
        verticalController.jumpTo(1200.0);
        await tester.pumpAndSettle();
        // Position was corrected.
        expect(verticalController.position.pixels, 1000.0);
        expect(horizontalController.position.pixels, 0.0);
        // Max scroll extent was updated to reflect reaching the end of the rows
        // after returning null.
        expect(verticalController.position.maxScrollExtent, 1000.0);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R5:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R5:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R7:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R7:C4')),
          const Rect.fromLTRB(800.0, 400.0, 1000.0, 600.0),
        );
        // No rows laid out before row 5, or after row 7.
        expect(find.text('R0:C0'), findsNothing);
        expect(find.text('R8:C0'), findsNothing);

        // Increase the number of rows
        await tester.pumpWidget(
          MaterialApp(
            home: getTableView(
              columnCount: 10,
              rowBuilder: (int index) {
                // There will only be 16 rows.
                if (index == 16) {
                  return null;
                }
                return largeSpan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // The position should not have changed.
        expect(verticalController.position.pixels, 1000.0);
        expect(horizontalController.position.pixels, 0.0);
        // Max scroll extent was updated to reflect we no longer know where the
        // end is, until the rowBuilder returns null again.
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        // The layout should not have changed.
        expect(find.text('R5:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R5:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R7:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R7:C4')),
          const Rect.fromLTRB(800.0, 400.0, 1000.0, 600.0),
        );
        // No rows laid out before row 5, but more rows were laid out into the
        // newly updated cacheExtent (row 8).
        expect(find.text('R0:C0'), findsNothing);
        expect(find.text('R8:C0'), findsOneWidget);
        // This exceeds the new bounds.
        verticalController.jumpTo(3200.0);
        await tester.pumpAndSettle();
        // Position was corrected.
        expect(verticalController.position.pixels, 2600.0);
        expect(horizontalController.position.pixels, 0.0);
        // Max scroll extent was updated to reflect reaching the end of the rows
        // after returning null again at the new index.
        expect(verticalController.position.maxScrollExtent, 2600.0);
        expect(horizontalController.position.maxScrollExtent, 1200.0);

        // Decrease the number of rows
        await tester.pumpWidget(
          MaterialApp(
            home: getTableView(
              columnCount: 10,
              rowBuilder: (int index) {
                // There will only be 5 rows.
                if (index == 5) {
                  return null;
                }
                return largeSpan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // The position should have changed.
        expect(verticalController.position.pixels, 400.0);
        expect(horizontalController.position.pixels, 0.0);
        // Max scroll extent was updated to the new end we have corrected to.
        expect(verticalController.position.maxScrollExtent, 400.0);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        // The layout updated.
        expect(find.text('R2:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R2:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C4')),
          const Rect.fromLTRB(800.0, 400.0, 1000.0, 600.0),
        );
        // No rows laid out after row 5.
        expect(find.text('R5:C0'), findsNothing);
      });

      testWidgets('Null terminated columns will update', (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: getTableView(
              rowCount: 10,
              columnBuilder: (int index) {
                // There will only be 8 columns.
                if (index == 8) {
                  return null;
                }
                return largeSpan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        // Change the horizontal scroll offset, validate more columns were
        // populated. This exceeds the bounds of the scroll view once the
        // columns have been null terminated.
        horizontalController.jumpTo(1400.0);
        await tester.pumpAndSettle();
        // Position was corrected.
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 800.0);
        // Max scroll extent was updated to reflect reaching the end of the
        // columns after returning null.
        expect(verticalController.position.maxScrollExtent, 1400.0);
        expect(horizontalController.position.maxScrollExtent, 800.0);
        expect(find.text('R0:C5'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C5')), const Rect.fromLTRB(200.0, 0.0, 400.0, 200.0));
        expect(find.text('R4:C7'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C7')),
          const Rect.fromLTRB(600.0, 800.0, 800.0, 1000.0),
        );
        // No Columns laid out before/after cache extent.
        expect(find.text('R0:C1'), findsNothing);
        expect(find.text('R0:C8'), findsNothing);
        // Columns in the cache extent.
        expect(find.text('R3:C2'), findsOneWidget); // leading
        expect(find.text('R3:C7'), findsOneWidget); // trailing
        // No rows laid out after cache extent.
        expect(find.text('R5:C5'), findsNothing);
        // Rows in the cache extent.
        expect(find.text('R4:C5'), findsOneWidget); // trailing

        // Increase the number of rows
        await tester.pumpWidget(
          MaterialApp(
            home: getTableView(
              rowCount: 10,
              columnBuilder: (int index) {
                // There will only be 16 column.
                if (index == 16) {
                  return null;
                }
                return largeSpan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // The position should not have changed.
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 800.0);
        // Max scroll extent was updated to reflect we no longer know where the
        // end is, until the rowBuilder returns null again.
        expect(verticalController.position.maxScrollExtent, 1400.0);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        // The layout should not have changed.
        expect(find.text('R0:C5'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C5')), const Rect.fromLTRB(200.0, 0.0, 400.0, 200.0));
        expect(find.text('R4:C7'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C7')),
          const Rect.fromLTRB(600.0, 800.0, 800.0, 1000.0),
        );
        // No Columns laid out before/after cache extent.
        expect(find.text('R0:C1'), findsNothing);
        expect(find.text('R0:C10'), findsNothing);
        // Columns in the cache extent.
        expect(find.text('R3:C2'), findsOneWidget); // leading
        expect(find.text('R3:C9'), findsOneWidget); // trailing
        // No rows laid out after cache extent.
        expect(find.text('R5:C5'), findsNothing);
        // Rows in the cache extent.
        expect(find.text('R4:C5'), findsOneWidget); // trailing
        // This exceeds the new bounds.
        horizontalController.jumpTo(3200.0);
        await tester.pumpAndSettle();
        // Position was corrected.
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 2400.0);
        // Max scroll extent was updated to reflect reaching the end of the
        // columns after returning null again at the new index.
        expect(verticalController.position.maxScrollExtent, 1400.0);
        expect(horizontalController.position.maxScrollExtent, 2400.0);

        // Decrease the number of columns
        await tester.pumpWidget(
          MaterialApp(
            home: getTableView(
              rowCount: 10,
              columnBuilder: (int index) {
                // There will only be 5 columns.
                if (index == 5) {
                  return null;
                }
                return largeSpan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // The position should have changed.
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 200.0);
        // Max scroll extent was updated to the new end we have corrected to.
        expect(verticalController.position.maxScrollExtent, 1400.0);
        expect(horizontalController.position.maxScrollExtent, 200.0);
        // The layout updated.
        expect(find.text('R0:C2'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C2')), const Rect.fromLTRB(200.0, 0.0, 400.0, 200.0));
        expect(find.text('R4:C4'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C4')),
          const Rect.fromLTRB(600.0, 800.0, 800.0, 1000.0),
        );
        // No columns laid out after column 5.
        expect(find.text('R0:C5'), findsNothing);
      });

      testWidgets('infinite columns can null terminate', (WidgetTester tester) async {
        // Nothing pinned ---
        var calledOutOfBounds = false;
        await tester.pumpWidget(
          MaterialApp(
            home: getTableView(
              rowCount: 10,
              columnBuilder: (int index) {
                // There will only be 10 columns.
                if (index == 10) {
                  return null;
                }
                if (index > 10) {
                  calledOutOfBounds = true;
                }
                return largeSpan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, 1400.00);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C5'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C5')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out beyond column 5.
        expect(find.text('R0:C6'), findsNothing);
        // Change the horizontal scroll offset, validate more columns were
        // populated. This exceeds the bounds of the scroll view once the
        // columns have been null terminated.
        horizontalController.jumpTo(1400.0);
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        // Position was corrected.
        expect(horizontalController.position.pixels, 1200.0);
        // After null terminating, the builder was not called further.
        expect(calledOutOfBounds, isFalse);
        // Max scroll extent was updated to reflect reaching the end of the
        // columns after returning null.
        expect(verticalController.position.maxScrollExtent, 1400.0);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R0:C6'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C6')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C9'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C9')),
          const Rect.fromLTRB(600.0, 800.0, 800.0, 1000.0),
        );
        // No Columns laid out before/after cache extent.
        expect(find.text('R0:C3'), findsNothing);
        expect(find.text('R0:C10'), findsNothing);
        // Columns in the cache extent.
        expect(find.text('R3:C4'), findsOneWidget); // leading
        expect(find.text('R3:C9'), findsOneWidget); // trailing
        // No rows laid out after cache extent.
        expect(find.text('R5:C5'), findsNothing);
        // Rows in the cache extent.
        expect(find.text('R4:C5'), findsOneWidget); // trailing

        await tester.pumpWidget(Container());

        // Pinned columns ---
        await tester.pumpWidget(
          MaterialApp(
            home: getTableView(
              rowCount: 10,
              pinnedColumnCount: 1,
              columnBuilder: (int index) {
                // There will only be 10 columns.
                if (index == 10) {
                  return null;
                }
                return largeSpan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, 1400.00);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C5'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C5')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out beyond column 5.
        expect(find.text('R0:C6'), findsNothing);
        // Change the horizontal scroll offset, validate more columns were
        // populated. This exceeds the bounds of the scroll view once the
        // columns have been null terminated.
        horizontalController.jumpTo(1400.0);
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        // Position was corrected.
        expect(horizontalController.position.pixels, 1200.0);
        // Max scroll extent was updated to reflect reaching the end of the
        // columns after returning null.
        expect(verticalController.position.maxScrollExtent, 1400.0);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R0:C6'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C6')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C9'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C9')),
          const Rect.fromLTRB(600.0, 800.0, 800.0, 1000.0),
        );
        // No columns laid out before column 5, or after column 9, except for
        // the pinned first column.
        expect(find.text('R0:C0'), findsOneWidget);
        expect(find.text('R0:C4'), findsNothing);
        expect(find.text('R0:C10'), findsNothing);

        await tester.pumpWidget(Container());

        // Pinned rows ---
        await tester.pumpWidget(
          MaterialApp(
            home: getTableView(
              rowCount: 10,
              pinnedRowCount: 1,
              columnBuilder: (int index) {
                // There will only be 10 columns.
                if (index == 10) {
                  return null;
                }
                return largeSpan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, 1400.00);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C5'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C5')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out beyond column 5.
        expect(find.text('R0:C6'), findsNothing);
        // Change the horizontal scroll offset, validate more columns were
        // populated. This exceeds the bounds of the scroll view once the
        // columns have been null terminated.
        horizontalController.jumpTo(1400.0);
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        // Position was corrected.
        expect(horizontalController.position.pixels, 1200.0);
        // Max scroll extent was updated to reflect reaching the end of the
        // columns after returning null.
        expect(verticalController.position.maxScrollExtent, 1400.0);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R0:C6'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C6')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C9'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C9')),
          const Rect.fromLTRB(600.0, 800.0, 800.0, 1000.0),
        );
        // No Columns laid out before/after cache extent.
        expect(find.text('R0:C3'), findsNothing);
        expect(find.text('R0:C10'), findsNothing);
        // Columns in the cache extent.
        expect(find.text('R3:C4'), findsOneWidget); // leading
        expect(find.text('R3:C9'), findsOneWidget); // trailing
        // No rows laid out after cache extent.
        expect(find.text('R5:C5'), findsNothing);
        // Rows in the cache extent.
        expect(find.text('R4:C5'), findsOneWidget); // trailing

        await tester.pumpWidget(Container());

        // Pinned columns and rows ---
        await tester.pumpWidget(
          MaterialApp(
            home: getTableView(
              rowCount: 10,
              pinnedRowCount: 1,
              pinnedColumnCount: 1,
              columnBuilder: (int index) {
                // There will only be 10 columns.
                if (index == 10) {
                  return null;
                }
                return largeSpan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, 1400.00);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C5'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C5')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out beyond column 5.
        expect(find.text('R0:C6'), findsNothing);
        // Change the horizontal scroll offset, validate more columns were
        // populated. This exceeds the bounds of the scroll view once the
        // columns have been null terminated.
        horizontalController.jumpTo(1400.0);
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        // Position was corrected.
        expect(horizontalController.position.pixels, 1200.0);
        // Max scroll extent was updated to reflect reaching the end of the
        // columns after returning null.
        expect(verticalController.position.maxScrollExtent, 1400.0);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R0:C6'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C6')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C9'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C9')),
          const Rect.fromLTRB(600.0, 800.0, 800.0, 1000.0),
        );
        // No columns laid out before column 5, or after column 9, except for
        // the pinned first column.
        expect(find.text('R0:C0'), findsOneWidget);
        expect(find.text('R0:C4'), findsNothing);
        expect(find.text('R0:C10'), findsNothing);
      });
      testWidgets('infinite rows & columns can null terminate', (WidgetTester tester) async {
        // Nothing pinned ---
        var calledRowOutOfBounds = false;
        var calledColumnOutOfBounds = false;
        await tester.pumpWidget(
          MaterialApp(
            home: getTableView(
              rowBuilder: (int index) {
                // There will only be 8 rows.
                if (index == 8) {
                  return null;
                }
                if (index > 8) {
                  calledRowOutOfBounds = true;
                }
                return largeSpan;
              },
              columnBuilder: (int index) {
                // There will only be 10 columns.
                if (index == 10) {
                  return null;
                }
                if (index > 10) {
                  calledColumnOutOfBounds = true;
                }
                return largeSpan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C5'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C5')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out beyond column 5.
        expect(find.text('R0:C6'), findsNothing);
        // No rows laid out beyond row 4.
        expect(find.text('R5:C0'), findsNothing);
        // Change the scroll offsets, validate more columns and rows were
        // populated.
        // These exceed the bounds of the scroll view once the column and row
        // builders have null terminated.
        horizontalController.jumpTo(1400.0);
        verticalController.jumpTo(1200.0);
        await tester.pumpAndSettle();
        // Position was corrected for both.
        expect(verticalController.position.pixels, 1000.0);
        expect(horizontalController.position.pixels, 1200.0);
        // After null terminating, the builders were not called further.
        expect(calledRowOutOfBounds, isFalse);
        expect(calledColumnOutOfBounds, isFalse);
        // Max scroll extents were updated to reflect reaching the ends after
        // returning null.
        expect(verticalController.position.maxScrollExtent, 1000.0);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R5:C6'), findsOneWidget);
        expect(tester.getRect(find.text('R5:C6')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R7:C9'), findsOneWidget);
        expect(tester.getRect(find.text('R7:C9')), const Rect.fromLTRB(600.0, 400.0, 800.0, 600.0));
        // No Columns laid out before/after cache extent.
        expect(find.text('R3:C0'), findsNothing);
        expect(find.text('R7:C3'), findsNothing);
        // Columns in the cache extent.
        expect(find.text('R4:C4'), findsOneWidget); // leading
        expect(find.text('R4:C9'), findsOneWidget); // trailing
        // No rows laid out before/after cache extent.
        expect(find.text('R0:C4'), findsNothing);
        expect(find.text('R2:C9'), findsNothing);
        // Rows in the cache extent.
        expect(find.text('R3:C6'), findsOneWidget); // leading
        expect(find.text('R7:C6'), findsOneWidget); // trailing

        await tester.pumpWidget(Container());

        // Pinned columns ---
        await tester.pumpWidget(
          MaterialApp(
            home: getTableView(
              rowBuilder: (int index) {
                // There will only be 8 rows.
                if (index == 8) {
                  return null;
                }
                return largeSpan;
              },
              pinnedColumnCount: 1,
              columnBuilder: (int index) {
                // There will only be 10 columns.
                if (index == 10) {
                  return null;
                }
                return largeSpan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C5'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C5')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out beyond column 5.
        expect(find.text('R0:C6'), findsNothing);
        // No rows laid out beyond row 4.
        expect(find.text('R5:C0'), findsNothing);
        // Change the scroll offsets, validate more columns and rows were
        // populated.
        // These exceed the bounds of the scroll view once the column and row
        // builders have null terminated.
        horizontalController.jumpTo(1400.0);
        verticalController.jumpTo(1200.0);
        await tester.pumpAndSettle();
        // Position was corrected for both.
        expect(verticalController.position.pixels, 1000.0);
        expect(horizontalController.position.pixels, 1200.0);
        // Max scroll extents were updated to reflect reaching the ends after
        // returning null.
        expect(verticalController.position.maxScrollExtent, 1000.0);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R5:C6'), findsOneWidget);
        expect(tester.getRect(find.text('R5:C6')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R7:C9'), findsOneWidget);
        expect(tester.getRect(find.text('R7:C9')), const Rect.fromLTRB(600.0, 400.0, 800.0, 600.0));
        // No Columns laid out before/after cache extent.
        expect(find.text('R3:C1'), findsNothing);
        expect(find.text('R3:C2'), findsNothing);
        // Columns in the cache extent.
        expect(find.text('R3:C5'), findsOneWidget); // leading
        expect(find.text('R3:C9'), findsOneWidget); // trailing
        // No rows laid out before/after cache extent.
        expect(find.text('R0:C5'), findsNothing);
        expect(find.text('R2:C5'), findsNothing);
        // Rows in the cache extent.
        expect(find.text('R3:C6'), findsOneWidget); // leading
        expect(find.text('R7:C6'), findsOneWidget); // trailing

        await tester.pumpWidget(Container());

        // Pinned rows ---
        await tester.pumpWidget(
          MaterialApp(
            home: getTableView(
              rowBuilder: (int index) {
                // There will only be 8 rows.
                if (index == 8) {
                  return null;
                }
                return largeSpan;
              },
              pinnedRowCount: 1,
              columnBuilder: (int index) {
                // There will only be 10 columns.
                if (index == 10) {
                  return null;
                }
                return largeSpan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C5'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C5')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out beyond column 5.
        expect(find.text('R0:C6'), findsNothing);
        // No rows laid out beyond row 4.
        expect(find.text('R5:C0'), findsNothing);
        // Change the scroll offsets, validate more columns and rows were
        // populated.
        // These exceed the bounds of the scroll view once the column and row
        // builders have null terminated.
        horizontalController.jumpTo(1400.0);
        verticalController.jumpTo(1200.0);
        await tester.pumpAndSettle();
        // Position was corrected for both.
        expect(verticalController.position.pixels, 1000.0);
        expect(horizontalController.position.pixels, 1200.0);
        // Max scroll extents were updated to reflect reaching the ends after
        // returning null.
        expect(verticalController.position.maxScrollExtent, 1000.0);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R5:C6'), findsOneWidget);
        expect(tester.getRect(find.text('R5:C6')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R7:C9'), findsOneWidget);
        expect(tester.getRect(find.text('R7:C9')), const Rect.fromLTRB(600.0, 400.0, 800.0, 600.0));
        // First pinned row.
        expect(find.text('R0:C6'), findsOneWidget);
        // No Columns laid out before/after cache extent.
        expect(find.text('R5:C0'), findsNothing);
        expect(find.text('R5:C1'), findsNothing);
        // Columns in the cache extent.
        expect(find.text('R5:C4'), findsOneWidget); // leading
        expect(find.text('R5:C9'), findsOneWidget); // trailing
        // No rows laid out before/after cache extent.
        expect(find.text('R1:C5'), findsNothing);
        expect(find.text('R2:C5'), findsNothing);
        // Rows in the cache extent.
        expect(find.text('R4:C6'), findsOneWidget); // leading
        expect(find.text('R7:C6'), findsOneWidget); // trailing

        await tester.pumpWidget(Container());

        // Pinned columns and rows ---
        await tester.pumpWidget(
          MaterialApp(
            home: getTableView(
              rowBuilder: (int index) {
                // There will only be 8 rows.
                if (index == 8) {
                  return null;
                }
                return largeSpan;
              },
              pinnedRowCount: 1,
              pinnedColumnCount: 1,
              columnBuilder: (int index) {
                // There will only be 10 columns.
                if (index == 10) {
                  return null;
                }
                return largeSpan;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R4:C5'), findsOneWidget);
        expect(
          tester.getRect(find.text('R4:C5')),
          const Rect.fromLTRB(1000.0, 800.0, 1200.0, 1000.0),
        );
        // No columns laid out beyond column 5.
        expect(find.text('R0:C6'), findsNothing);
        // No rows laid out beyond row 4.
        expect(find.text('R5:C0'), findsNothing);
        // Change the scroll offsets, validate more columns and rows were
        // populated.
        // These exceed the bounds of the scroll view once the column and row
        // builders have null terminated.
        horizontalController.jumpTo(1400.0);
        verticalController.jumpTo(1200.0);
        await tester.pumpAndSettle();
        // Position was corrected for both.
        expect(verticalController.position.pixels, 1000.0);
        expect(horizontalController.position.pixels, 1200.0);
        // Max scroll extents were updated to reflect reaching the ends after
        // returning null.
        expect(verticalController.position.maxScrollExtent, 1000.0);
        expect(horizontalController.position.maxScrollExtent, 1200.0);
        expect(find.text('R5:C6'), findsOneWidget);
        expect(tester.getRect(find.text('R5:C6')), const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0));
        expect(find.text('R7:C9'), findsOneWidget);
        expect(tester.getRect(find.text('R7:C9')), const Rect.fromLTRB(600.0, 400.0, 800.0, 600.0));
        // No columns laid out before column 5, or after column 9, except for
        //the first pinned column.
        expect(find.text('R5:C0'), findsOneWidget);
        expect(find.text('R5:C4'), findsNothing);
        expect(find.text('R5:C10'), findsNothing);
        // No rows laid out before row 4, or after row 7, except for first
        // pinned row.
        expect(find.text('R0:C6'), findsOneWidget);
        expect(find.text('R3:C6'), findsNothing);
        expect(find.text('R8:C6'), findsNothing);
      });
      testWidgets('merged cells work with lazy layout computation', (WidgetTester tester) async {
        // When columns and rows are finite, the layout is eagerly computed and
        // the children are lazily laid out. This makes computing merged cell
        // layouts easy. In an infinite world, the layout is also lazily
        // computed, so not all of the information may be available for a merged
        // cell if it extends into an area we have not computed the layout for
        // yet.
        const ({int start, int span}) rowConfig = (start: 0, span: 10);
        final mergedRows = List<int>.generate(10, (int index) => index);
        const ({int start, int span}) columnConfig = (start: 1, span: 10);
        final mergedColumns = List<int>.generate(10, (int index) => index + 1);
        await tester.pumpWidget(
          MaterialApp(
            home: getTableView(
              cellBuilder: (_, TableVicinity vicinity) {
                // Merged row
                if (mergedRows.contains(vicinity.row) && vicinity.column == 0) {
                  return TableViewCell(
                    rowMergeStart: rowConfig.start,
                    rowMergeSpan: rowConfig.span,
                    child: const Text('R0:C0'),
                  );
                }
                // Merged column
                if (mergedColumns.contains(vicinity.column) && vicinity.row == 0) {
                  return TableViewCell(
                    columnMergeStart: columnConfig.start,
                    columnMergeSpan: columnConfig.span,
                    child: const Text('R0:C1'),
                  );
                }
                return TableViewCell(child: Text('R${vicinity.row}:C${vicinity.column}'));
              },
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(verticalController.position.maxScrollExtent, double.infinity);
        expect(horizontalController.position.maxScrollExtent, double.infinity);
        expect(find.text('R0:C0'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTRB(0.0, 0.0, 200.0, 2000.0));
        expect(find.text('R0:C1'), findsOneWidget);
        expect(tester.getRect(find.text('R0:C1')), const Rect.fromLTRB(200.0, 0.0, 2200.0, 200.0));
        expect(find.text('R1:C1'), findsOneWidget);
        expect(tester.getRect(find.text('R1:C1')), const Rect.fromLTRB(200.0, 200.0, 400.0, 400.0));
      });

      testWidgets(
        'merged column that exceeds metrics will assert',
        // The build throws an assertion error which prevents the table from
        // properly disposing the elements.
        experimentalLeakTesting: LeakTesting.settings.withIgnoredAll(),
        (WidgetTester tester) async {
          final exceptions = <Object>[];
          final FlutterExceptionHandler? oldHandler = FlutterError.onError;
          FlutterError.onError = (FlutterErrorDetails details) {
            exceptions.add(details.exception);
          };
          const ({int start, int span}) columnConfig = (start: 1, span: 10);
          final mergedColumns = List<int>.generate(10, (int index) => index + 1);
          await tester.pumpWidget(
            MaterialApp(
              home: getTableView(
                columnBuilder: (int index) {
                  // There will only be 8 columns, but the merge is set up for 10.
                  if (index == 8) {
                    return null;
                  }
                  return largeSpan;
                },
                cellBuilder: (_, TableVicinity vicinity) {
                  // Merged column
                  if (mergedColumns.contains(vicinity.column) && vicinity.row == 0) {
                    return TableViewCell(
                      columnMergeStart: columnConfig.start,
                      columnMergeSpan: columnConfig.span,
                      child: const Text('R0:C1'),
                    );
                  }
                  return TableViewCell(child: Text('R${vicinity.row}:C${vicinity.column}'));
                },
              ),
            ),
          );
          await tester.pumpWidget(const SizedBox());
          FlutterError.onError = oldHandler;
          expect(exceptions, hasLength(3));
          expect(
            exceptions.first.toString(),
            contains(
              'The merged cell containing (row: 0, column: 1) is '
              'missing TableSpan information necessary for layout. The '
              'columnBuilder returned null, signifying the end, at column 8 but '
              'the merged cell is configured to end with column 10.',
            ),
          );
        },
      );

      testWidgets(
        'merged row that exceeds metrics will assert',
        // The build throws an assertion error which prevents the table from
        // properly disposing the elements.
        experimentalLeakTesting: LeakTesting.settings.withIgnoredAll(),
        (WidgetTester tester) async {
          final exceptions = <Object>[];
          final FlutterExceptionHandler? oldHandler = FlutterError.onError;
          FlutterError.onError = (FlutterErrorDetails details) {
            exceptions.add(details.exception);
          };
          const ({int start, int span}) rowConfig = (start: 0, span: 10);
          final mergedRows = List<int>.generate(10, (int index) => index);
          await tester.pumpWidget(
            MaterialApp(
              home: getTableView(
                rowBuilder: (int index) {
                  // There will only be 8 rows, but the merge is set up for 9.
                  if (index == 8) {
                    return null;
                  }
                  return largeSpan;
                },
                cellBuilder: (_, TableVicinity vicinity) {
                  // Merged column
                  if (mergedRows.contains(vicinity.row) && vicinity.column == 0) {
                    return TableViewCell(
                      rowMergeStart: rowConfig.start,
                      rowMergeSpan: rowConfig.span,
                      child: const Text('R0:C0'),
                    );
                  }
                  return TableViewCell(child: Text('R${vicinity.row}:C${vicinity.column}'));
                },
              ),
            ),
          );
          await tester.pumpWidget(const SizedBox());
          FlutterError.onError = oldHandler;
          expect(exceptions, hasLength(3));
          expect(
            exceptions.first.toString(),
            contains(
              'The merged cell containing (row: 0, column: 0) is '
              'missing TableSpan information necessary for layout. The '
              'rowBuilder returned null, signifying the end, at row 8 but '
              'the merged cell is configured to end with row 9.',
            ),
          );
        },
      );

      testWidgets('Binary search correctly finds first/last non-pinned cells', (
        WidgetTester tester,
      ) async {
        Future<void> runScrollTest(Widget tableView) async {
          await tester.pumpWidget(MaterialApp(home: tableView));
          await tester.pumpAndSettle();
          expect(verticalController.position.pixels, 0.0);
          expect(horizontalController.position.pixels, 0.0);
          expect(find.text('R0:C0'), findsOneWidget);
          expect(find.text('R4:C5'), findsOneWidget);
          // No columns laid out beyond column 5.
          expect(find.text('R0:C6'), findsNothing);
          // Change the vertical scroll offset, validate more rows were
          verticalController.jumpTo(1000000.0);
          await tester.pump();
          expect(find.text('R5000:C0'), findsOneWidget);
          expect(find.text('R5004:C0'), findsOneWidget);
          expect(find.text('R4990:C0'), findsNothing); // Not laid out
          expect(find.text('R5007:C0'), findsNothing); // Not laid out
          await tester.pumpWidget(Container());
        }

        // infinite rows & columns
        await runScrollTest(getTableView());

        // finite rows & columns
        await runScrollTest(getTableView(rowCount: 10000, columnCount: 200));
      });
    });
  });

  group('TableView.list', () {
    testWidgets('creates correct delegate', (WidgetTester tester) async {
      final widget = TableView.list(
        rowBuilder: (_) => span,
        columnBuilder: (_) => span,
        cells: const <List<TableViewCell>>[
          <TableViewCell>[cell, cell, cell],
          <TableViewCell>[cell, cell, cell],
        ],
      );

      await tester.pumpWidget(widget);

      final TwoDimensionalScrollView tableView = tester.widget<TwoDimensionalScrollView>(
        find.byWidgetPredicate((widget) => widget is TwoDimensionalScrollView),
      );

      final delegate = tableView.delegate as TableCellListDelegate;
      expect(delegate.pinnedRowCount, 0);
      expect(delegate.pinnedRowCount, 0);
      expect(delegate.rowCount, 2);
      expect(delegate.columnCount, 3);
      expect(delegate.buildColumn(0), span);
      expect(delegate.buildRow(0), span);
      expect(delegate.children[0][0], cell);
    });

    test('asserts correct counts', () {
      TableView? tableView;
      expect(
        () {
          tableView = TableView.list(
            cells: const <List<TableViewCell>>[
              <TableViewCell>[cell],
            ],
            columnBuilder: (_) => span,
            rowBuilder: (_) => span,
            pinnedColumnCount: -1, // asserts
          );
        },
        throwsA(
          isA<AssertionError>().having(
            (AssertionError error) => error.toString(),
            'description',
            contains('pinnedColumnCount >= 0'),
          ),
        ),
      );
      expect(
        () {
          tableView = TableView.list(
            cells: const <List<TableViewCell>>[
              <TableViewCell>[cell],
            ],
            columnBuilder: (_) => span,
            rowBuilder: (_) => span,
            pinnedRowCount: -1, // asserts
          );
        },
        throwsA(
          isA<AssertionError>().having(
            (AssertionError error) => error.toString(),
            'description',
            contains('pinnedRowCount >= 0'),
          ),
        ),
      );
      expect(tableView, isNull);
    });
  });

  group('RenderTableViewport', () {
    testWidgets('parent data and table vicinities', (WidgetTester tester) async {
      final childKeys = <TableVicinity, UniqueKey>{};
      const span = TableSpan(extent: FixedTableSpanExtent(200));
      final tableView = TableView.builder(
        rowCount: 5,
        columnCount: 5,
        columnBuilder: (_) => span,
        rowBuilder: (_) => span,
        cellBuilder: (_, TableVicinity vicinity) {
          childKeys[vicinity] = childKeys[vicinity] ?? UniqueKey();
          return TableViewCell(child: SizedBox.square(key: childKeys[vicinity], dimension: 200));
        },
      );
      TableViewParentData parentDataOf(RenderBox child) {
        return child.parentData! as TableViewParentData;
      }

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();
      final RenderTwoDimensionalViewport viewport = getViewport(tester, childKeys.values.first);
      expect(viewport.mainAxis, Axis.vertical);
      // first child
      TableVicinity vicinity = TableVicinity.zero;
      TableViewParentData parentData = parentDataOf(viewport.firstChild!);
      expect(parentData.vicinity, vicinity);
      expect(parentData.layoutOffset, Offset.zero);
      expect(parentData.isVisible, isTrue);
      // after first child
      vicinity = const TableVicinity(column: 1, row: 0);

      parentData = parentDataOf(viewport.childAfter(viewport.firstChild!)!);
      expect(parentData.vicinity, vicinity);
      expect(parentData.layoutOffset, const Offset(200, 0.0));
      expect(parentData.isVisible, isTrue);
      // before first child (none)
      expect(viewport.childBefore(viewport.firstChild!), isNull);

      // last child
      vicinity = const TableVicinity(column: 4, row: 4);
      parentData = parentDataOf(viewport.lastChild!);
      expect(parentData.vicinity, vicinity);
      expect(parentData.layoutOffset, const Offset(800.0, 800.0));
      expect(parentData.isVisible, isFalse);
      // after last child (none)
      expect(viewport.childAfter(viewport.lastChild!), isNull);
      // before last child
      vicinity = const TableVicinity(column: 3, row: 4);
      parentData = parentDataOf(viewport.childBefore(viewport.lastChild!)!);
      expect(parentData.vicinity, vicinity);
      expect(parentData.layoutOffset, const Offset(600.0, 800.0));
      expect(parentData.isVisible, isFalse);
    });

    testWidgets('TableSpanPadding', (WidgetTester tester) async {
      final childKeys = <TableVicinity, UniqueKey>{};
      const columnSpan = TableSpan(
        extent: FixedTableSpanExtent(200),
        padding: TableSpanPadding(leading: 10.0, trailing: 20.0),
      );
      const rowSpan = TableSpan(
        extent: FixedTableSpanExtent(200),
        padding: TableSpanPadding(leading: 30.0, trailing: 40.0),
      );
      var tableView = TableView.builder(
        rowCount: 2,
        columnCount: 2,
        columnBuilder: (_) => columnSpan,
        rowBuilder: (_) => rowSpan,
        cellBuilder: (_, TableVicinity vicinity) {
          childKeys[vicinity] = childKeys[vicinity] ?? UniqueKey();
          return TableViewCell(child: SizedBox.square(key: childKeys[vicinity], dimension: 200));
        },
      );
      TableViewParentData parentDataOf(RenderBox child) {
        return child.parentData! as TableViewParentData;
      }

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();
      RenderTwoDimensionalViewport viewport = getViewport(tester, childKeys.values.first);
      // first child
      TableVicinity vicinity = TableVicinity.zero;
      TableViewParentData parentData = parentDataOf(viewport.firstChild!);
      expect(parentData.vicinity, vicinity);
      expect(
        parentData.layoutOffset,
        const Offset(
          10.0, // Leading 10 pixels before first column
          30.0, // leading 30 pixels before first row
        ),
      );
      // after first child
      vicinity = const TableVicinity(column: 1, row: 0);

      parentData = parentDataOf(viewport.childAfter(viewport.firstChild!)!);
      expect(parentData.vicinity, vicinity);
      expect(
        parentData.layoutOffset,
        const Offset(
          240, // 10 leading + 200 first column + 20 trailing + 10 leading
          30.0, // leading 30 pixels before first row
        ),
      );

      // last child
      vicinity = const TableVicinity(column: 1, row: 1);
      parentData = parentDataOf(viewport.lastChild!);
      expect(parentData.vicinity, vicinity);
      expect(
        parentData.layoutOffset,
        const Offset(
          240.0, // 10 leading + 200 first column + 20 trailing + 10 leading
          300.0, // 30 leading + 200 first row + 40 trailing + 30 leading
        ),
      );

      // reverse
      tableView = TableView.builder(
        rowCount: 2,
        columnCount: 2,
        verticalDetails: const ScrollableDetails.vertical(reverse: true),
        horizontalDetails: const ScrollableDetails.horizontal(reverse: true),
        columnBuilder: (_) => columnSpan,
        rowBuilder: (_) => rowSpan,
        cellBuilder: (_, TableVicinity vicinity) {
          childKeys[vicinity] = childKeys[vicinity] ?? UniqueKey();
          return TableViewCell(child: SizedBox.square(key: childKeys[vicinity], dimension: 200));
        },
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();
      viewport = getViewport(tester, childKeys.values.first);
      // first child
      vicinity = TableVicinity.zero;
      parentData = parentDataOf(viewport.firstChild!);
      expect(parentData.vicinity, vicinity);
      // layoutOffset is later corrected for reverse in the paintOffset
      expect(parentData.paintOffset, const Offset(590.0, 370.0));
      // after first child
      vicinity = const TableVicinity(column: 1, row: 0);

      parentData = parentDataOf(viewport.childAfter(viewport.firstChild!)!);
      expect(parentData.vicinity, vicinity);
      expect(parentData.paintOffset, const Offset(360.0, 370.0));

      // last child
      vicinity = const TableVicinity(column: 1, row: 1);
      parentData = parentDataOf(viewport.lastChild!);
      expect(parentData.vicinity, vicinity);
      expect(parentData.paintOffset, const Offset(360.0, 100.0));
    });

    testWidgets('TableSpan gesture hit testing', (WidgetTester tester) async {
      var tapCounter = 0;
      // Rows
      var tableView = TableView.builder(
        rowCount: 50,
        columnCount: 50,
        columnBuilder: (_) => span,
        rowBuilder: (int index) => index.isEven ? getTappableSpan(index, () => tapCounter++) : span,
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: SizedBox.square(
              dimension: 100,
              child: Text('Row: ${vicinity.row} Column: ${vicinity.column}'),
            ),
          );
        },
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();

      // Even rows are set up for taps.
      expect(tapCounter, 0);
      // Tap along along a row
      await tester.tap(find.text('Row: 0 Column: 0'));
      await tester.tap(find.text('Row: 0 Column: 1'));
      await tester.tap(find.text('Row: 0 Column: 2'));
      await tester.tap(find.text('Row: 0 Column: 3'));
      expect(tapCounter, 4);
      // Tap along some odd rows
      await tester.tap(find.text('Row: 1 Column: 0'));
      await tester.tap(find.text('Row: 1 Column: 1'));
      await tester.tap(find.text('Row: 3 Column: 2'));
      await tester.tap(find.text('Row: 5 Column: 3'));
      expect(tapCounter, 4);
      // Check other even rows
      await tester.tap(find.text('Row: 2 Column: 1'));
      await tester.tap(find.text('Row: 2 Column: 2'));
      await tester.tap(find.text('Row: 4 Column: 4'));
      await tester.tap(find.text('Row: 4 Column: 5'));
      expect(tapCounter, 8);

      // Columns
      tapCounter = 0;
      tableView = TableView.builder(
        rowCount: 50,
        columnCount: 50,
        rowBuilder: (_) => span,
        columnBuilder: (int index) =>
            index.isEven ? getTappableSpan(index, () => tapCounter++) : span,
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: SizedBox.square(
              dimension: 100,
              child: Text('Row: ${vicinity.row} Column: ${vicinity.column}'),
            ),
          );
        },
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();

      // Even columns are set up for taps.
      expect(tapCounter, 0);
      // Tap along along a column
      await tester.tap(find.text('Row: 1 Column: 0'));
      await tester.tap(find.text('Row: 2 Column: 0'));
      await tester.tap(find.text('Row: 3 Column: 0'));
      await tester.tap(find.text('Row: 4 Column: 0'));
      expect(tapCounter, 4);
      // Tap along some odd columns
      await tester.tap(find.text('Row: 1 Column: 1'));
      await tester.tap(find.text('Row: 2 Column: 1'));
      await tester.tap(find.text('Row: 3 Column: 3'));
      await tester.tap(find.text('Row: 4 Column: 3'));
      expect(tapCounter, 4);
      // Check other even columns
      await tester.tap(find.text('Row: 2 Column: 2'));
      await tester.tap(find.text('Row: 3 Column: 2'));
      await tester.tap(find.text('Row: 4 Column: 4'));
      await tester.tap(find.text('Row: 5 Column: 4'));
      expect(tapCounter, 8);

      // Intersecting - main axis sets precedence
      var rowTapCounter = 0;
      var columnTapCounter = 0;
      tableView = TableView.builder(
        rowCount: 50,
        columnCount: 50,
        rowBuilder: (int index) =>
            index.isEven ? getTappableSpan(index, () => rowTapCounter++) : span,
        columnBuilder: (int index) =>
            index.isEven ? getTappableSpan(index, () => columnTapCounter++) : span,
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: SizedBox.square(
              dimension: 100,
              child: Text('Row: ${vicinity.row} Column: ${vicinity.column}'),
            ),
          );
        },
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();

      // Even columns and rows are set up for taps, mainAxis is vertical by
      // default, meaning row major order. Rows should take precedence where they
      // intersect at even indices.
      expect(columnTapCounter, 0);
      expect(rowTapCounter, 0);
      // Tap where non intersecting, but even.
      await tester.tap(find.text('Row: 2 Column: 3')); // Row
      await tester.tap(find.text('Row: 4 Column: 5')); // Row
      await tester.tap(find.text('Row: 3 Column: 2')); // Column
      await tester.tap(find.text('Row: 1 Column: 6')); // Column
      expect(columnTapCounter, 2);
      expect(rowTapCounter, 2);
      // Tap where both are odd and nothing should receive a tap.
      await tester.tap(find.text('Row: 1 Column: 1'));
      await tester.tap(find.text('Row: 3 Column: 1'));
      await tester.tap(find.text('Row: 3 Column: 3'));
      await tester.tap(find.text('Row: 5 Column: 3'));
      expect(columnTapCounter, 2);
      expect(rowTapCounter, 2);
      // Check intersections.
      await tester.tap(find.text('Row: 2 Column: 2'));
      await tester.tap(find.text('Row: 4 Column: 2'));
      await tester.tap(find.text('Row: 2 Column: 4'));
      await tester.tap(find.text('Row: 4 Column: 4'));
      expect(columnTapCounter, 2);
      expect(rowTapCounter, 6); // Rows took precedence

      // Change mainAxis
      rowTapCounter = 0;
      columnTapCounter = 0;
      tableView = TableView.builder(
        mainAxis: Axis.horizontal,
        rowCount: 50,
        columnCount: 50,
        rowBuilder: (int index) =>
            index.isEven ? getTappableSpan(index, () => rowTapCounter++) : span,
        columnBuilder: (int index) =>
            index.isEven ? getTappableSpan(index, () => columnTapCounter++) : span,
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: SizedBox.square(
              dimension: 100,
              child: Text('Row: ${vicinity.row} Column: ${vicinity.column}'),
            ),
          );
        },
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();
      expect(rowTapCounter, 0);
      expect(columnTapCounter, 0);

      // Check intersections.
      await tester.tap(find.text('Row: 2 Column: 2'));
      await tester.tap(find.text('Row: 4 Column: 2'));
      await tester.tap(find.text('Row: 2 Column: 4'));
      await tester.tap(find.text('Row: 4 Column: 4'));
      expect(columnTapCounter, 4); // Columns took precedence
      expect(rowTapCounter, 0);
    });

    testWidgets('provides correct details in TableSpanExtentDelegate', (WidgetTester tester) async {
      final columnExtent = TestTableSpanExtent();
      final rowExtent = TestTableSpanExtent();
      final verticalController = ScrollController();
      final horizontalController = ScrollController();
      addTearDown(() {
        verticalController.dispose();
        horizontalController.dispose();
      });
      final Widget tableView = TableView.builder(
        rowCount: 10,
        columnCount: 10,
        columnBuilder: (_) => TableSpan(extent: columnExtent),
        rowBuilder: (_) => TableSpan(extent: rowExtent),
        cellBuilder: (_, TableVicinity vicinity) {
          return const TableViewCell(child: SizedBox.square(dimension: 100));
        },
        verticalDetails: ScrollableDetails.vertical(controller: verticalController),
        horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();
      expect(verticalController.position.pixels, 0.0);
      expect(horizontalController.position.pixels, 0.0);
      // Represents the last delegate provided to the last row and column
      expect(columnExtent.delegate.precedingExtent, 900.0);
      expect(columnExtent.delegate.viewportExtent, 800.0);
      expect(rowExtent.delegate.precedingExtent, 900.0);
      expect(rowExtent.delegate.viewportExtent, 600.0);

      verticalController.jumpTo(10.0);
      await tester.pump();
      expect(verticalController.position.pixels, 10.0);
      expect(horizontalController.position.pixels, 0.0);
      // Represents the last delegate provided to the last row and column
      expect(columnExtent.delegate.precedingExtent, 900.0);
      expect(columnExtent.delegate.viewportExtent, 800.0);
      expect(rowExtent.delegate.precedingExtent, 900.0);
      expect(rowExtent.delegate.viewportExtent, 600.0);

      horizontalController.jumpTo(10.0);
      await tester.pump();
      expect(verticalController.position.pixels, 10.0);
      expect(horizontalController.position.pixels, 10.0);
      // Represents the last delegate provided to the last row and column
      expect(columnExtent.delegate.precedingExtent, 900.0);
      expect(columnExtent.delegate.viewportExtent, 800.0);
      expect(rowExtent.delegate.precedingExtent, 900.0);
      expect(rowExtent.delegate.viewportExtent, 600.0);
    });

    testWidgets('First row/column layout based on padding', (WidgetTester tester) async {
      // Huge padding, first span layout
      // Column-wise
      var tableView = TableView.builder(
        rowCount: 50,
        columnCount: 50,
        columnBuilder: (_) => const TableSpan(
          extent: FixedTableSpanExtent(100),
          // This padding is so high, only the first column should be laid out.
          padding: TableSpanPadding(leading: 2000),
        ),
        rowBuilder: (_) => span,
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: SizedBox.square(
              dimension: 100,
              child: Text('Row: ${vicinity.row} Column: ${vicinity.column}'),
            ),
          );
        },
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();
      // All of these children are so offset by the column padding that they are
      // outside of the viewport and cache extent, so all but the very
      // first column is laid out. This is so that the ability to scroll the
      // table through means such as focus traversal are still accessible.
      expect(find.text('Row: 0 Column: 0'), findsOneWidget);
      expect(find.text('Row: 1 Column: 0'), findsOneWidget);
      expect(find.text('Row: 0 Column: 1'), findsNothing);
      expect(find.text('Row: 1 Column: 1'), findsNothing);
      expect(find.text('Row: 0 Column: 2'), findsNothing);
      expect(find.text('Row: 1 Column: 2'), findsNothing);

      // Row-wise
      tableView = TableView.builder(
        rowCount: 50,
        columnCount: 50,
        // This padding is so high, no children should be laid out.
        rowBuilder: (_) => const TableSpan(
          extent: FixedTableSpanExtent(100),
          padding: TableSpanPadding(leading: 2000),
        ),
        columnBuilder: (_) => span,
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: SizedBox.square(
              dimension: 100,
              child: Text('Row: ${vicinity.row} Column: ${vicinity.column}'),
            ),
          );
        },
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();
      // All of these children are so offset by the row padding that they are
      // outside of the viewport and cache extent, so all but the very
      // first row is laid out. This is so that the ability to scroll the
      // table through means such as focus traversal are still accessible.
      expect(find.text('Row: 0 Column: 0'), findsOneWidget);
      expect(find.text('Row: 0 Column: 1'), findsOneWidget);
      expect(find.text('Row: 1 Column: 0'), findsNothing);
      expect(find.text('Row: 1 Column: 1'), findsNothing);
      expect(find.text('Row: 2 Column: 0'), findsNothing);
      expect(find.text('Row: 2 Column: 1'), findsNothing);
    });

    testWidgets('lazy layout accounts for gradually accrued padding', (WidgetTester tester) async {
      // Check with gradually accrued paddings
      // Column-wise
      var tableView = TableView.builder(
        // Pin scrollCacheExtent so assertions do not depend on the framework default.
        scrollCacheExtent: const ScrollCacheExtent.pixels(250.0),
        rowCount: 50,
        columnCount: 50,
        columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(200)),
        rowBuilder: (_) => span,
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: SizedBox.square(
              dimension: 200,
              child: Text('Row: ${vicinity.row} Column: ${vicinity.column}'),
            ),
          );
        },
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();

      // No padding here, check all lazily laid out columns in one row.
      expect(find.text('Row: 0 Column: 0'), findsOneWidget);
      expect(find.text('Row: 0 Column: 1'), findsOneWidget);
      expect(find.text('Row: 0 Column: 2'), findsOneWidget);
      expect(find.text('Row: 0 Column: 3'), findsOneWidget);
      expect(find.text('Row: 0 Column: 4'), findsOneWidget);
      expect(find.text('Row: 0 Column: 5'), findsOneWidget);
      expect(find.text('Row: 0 Column: 6'), findsNothing);

      tableView = TableView.builder(
        // Pin scrollCacheExtent so assertions do not depend on the framework default.
        scrollCacheExtent: const ScrollCacheExtent.pixels(250.0),
        rowCount: 50,
        columnCount: 50,
        columnBuilder: (_) => const TableSpan(
          extent: FixedTableSpanExtent(200),
          padding: TableSpanPadding(trailing: 200),
        ),
        rowBuilder: (_) => span,
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: SizedBox.square(
              dimension: 200,
              child: Text('Row: ${vicinity.row} Column: ${vicinity.column}'),
            ),
          );
        },
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();

      // Fewer children laid out.
      expect(find.text('Row: 0 Column: 0'), findsOneWidget);
      expect(find.text('Row: 0 Column: 1'), findsOneWidget);
      expect(find.text('Row: 0 Column: 2'), findsOneWidget);
      expect(find.text('Row: 0 Column: 3'), findsNothing);
      expect(find.text('Row: 0 Column: 4'), findsNothing);
      expect(find.text('Row: 0 Column: 5'), findsNothing);
      expect(find.text('Row: 0 Column: 6'), findsNothing);

      // Row-wise
      tableView = TableView.builder(
        // Pin scrollCacheExtent so assertions do not depend on the framework default.
        scrollCacheExtent: const ScrollCacheExtent.pixels(250.0),
        rowCount: 50,
        columnCount: 50,
        rowBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(200)),
        columnBuilder: (_) => span,
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: SizedBox.square(
              dimension: 200,
              child: Text('Row: ${vicinity.row} Column: ${vicinity.column}'),
            ),
          );
        },
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();

      // No padding here, check all lazily laid out rows in one column.
      expect(find.text('Row: 0 Column: 0'), findsOneWidget);
      expect(find.text('Row: 1 Column: 0'), findsOneWidget);
      expect(find.text('Row: 2 Column: 0'), findsOneWidget);
      expect(find.text('Row: 3 Column: 0'), findsOneWidget);
      expect(find.text('Row: 4 Column: 0'), findsOneWidget);
      expect(find.text('Row: 5 Column: 0'), findsNothing);

      tableView = TableView.builder(
        // Pin scrollCacheExtent so assertions do not depend on the framework default.
        scrollCacheExtent: const ScrollCacheExtent.pixels(250.0),
        rowCount: 50,
        columnCount: 50,
        rowBuilder: (_) => const TableSpan(
          extent: FixedTableSpanExtent(200),
          padding: TableSpanPadding(trailing: 200),
        ),
        columnBuilder: (_) => span,
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: SizedBox.square(
              dimension: 200,
              child: Text('Row: ${vicinity.row} Column: ${vicinity.column}'),
            ),
          );
        },
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();

      // Fewer children laid out.
      expect(find.text('Row: 0 Column: 0'), findsOneWidget);
      expect(find.text('Row: 1 Column: 0'), findsOneWidget);
      expect(find.text('Row: 2 Column: 0'), findsOneWidget);
      expect(find.text('Row: 3 Column: 0'), findsNothing);
      expect(find.text('Row: 4 Column: 0'), findsNothing);
      expect(find.text('Row: 5 Column: 0'), findsNothing);

      // Check padding with pinned rows and columns
      // TODO(Piinks): Pinned rows/columns are not lazily laid out, should check
      //  for assertions in this case. Will add in https://github.com/flutter/flutter/issues/136833
    });

    testWidgets('regular layout - no pinning', (WidgetTester tester) async {
      final verticalController = ScrollController();
      final horizontalController = ScrollController();
      addTearDown(() {
        verticalController.dispose();
        horizontalController.dispose();
      });
      final Widget tableView = TableView.builder(
        // Pin scrollCacheExtent so assertions do not depend on the framework default.
        scrollCacheExtent: const ScrollCacheExtent.pixels(250.0),
        rowCount: 50,
        columnCount: 50,
        columnBuilder: (_) => span,
        rowBuilder: (_) => span,
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: SizedBox.square(
              dimension: 100,
              child: Text('Row: ${vicinity.row} Column: ${vicinity.column}'),
            ),
          );
        },
        verticalDetails: ScrollableDetails.vertical(controller: verticalController),
        horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();
      expect(find.text('Row: 0 Column: 0'), findsOneWidget);
      expect(find.text('Row: 1 Column: 0'), findsOneWidget);
      expect(find.text('Row: 0 Column: 1'), findsOneWidget);
      expect(find.text('Row: 1 Column: 1'), findsOneWidget);
      // Within the cacheExtent
      expect(find.text('Row: 3 Column: 0'), findsOneWidget);
      expect(find.text('Row: 4 Column: 0'), findsOneWidget);
      expect(find.text('Row: 0 Column: 4'), findsOneWidget);
      expect(find.text('Row: 1 Column: 5'), findsOneWidget);
      // Outside of the cacheExtent
      expect(find.text('Row: 10 Column: 10'), findsNothing);
      expect(find.text('Row: 11 Column: 10'), findsNothing);
      expect(find.text('Row: 10 Column: 11'), findsNothing);
      expect(find.text('Row: 11 Column: 11'), findsNothing);

      // Let's scroll!
      verticalController.jumpTo(verticalController.position.maxScrollExtent);
      await tester.pump();
      expect(verticalController.position.pixels, 4400.0);
      expect(horizontalController.position.pixels, 0.0);
      expect(find.text('Row: 49 Column: 0'), findsOneWidget);
      expect(find.text('Row: 48 Column: 0'), findsOneWidget);
      expect(find.text('Row: 49 Column: 1'), findsOneWidget);
      expect(find.text('Row: 48 Column: 1'), findsOneWidget);
      // Within the CacheExtent
      expect(find.text('Row: 49 Column: 4'), findsOneWidget);
      expect(find.text('Row: 48 Column: 5'), findsOneWidget);
      // Not around.
      expect(find.text('Row: 0 Column: 0'), findsNothing);
      expect(find.text('Row: 1 Column: 0'), findsNothing);
      expect(find.text('Row: 0 Column: 1'), findsNothing);
      expect(find.text('Row: 1 Column: 1'), findsNothing);

      // Let's scroll some more!
      horizontalController.jumpTo(verticalController.position.maxScrollExtent);
      await tester.pump();
      expect(verticalController.position.pixels, 4400.0);
      expect(horizontalController.position.pixels, 4400.0);
      expect(find.text('Row: 49 Column: 49'), findsOneWidget);
      expect(find.text('Row: 48 Column: 49'), findsOneWidget);
      expect(find.text('Row: 49 Column: 48'), findsOneWidget);
      expect(find.text('Row: 48 Column: 48'), findsOneWidget);
      // Nothing within the CacheExtent
      expect(find.text('Row: 50 Column: 50'), findsNothing);
      expect(find.text('Row: 51 Column: 51'), findsNothing);
      // Not around.
      expect(find.text('Row: 0 Column: 0'), findsNothing);
      expect(find.text('Row: 1 Column: 0'), findsNothing);
      expect(find.text('Row: 0 Column: 1'), findsNothing);
      expect(find.text('Row: 1 Column: 1'), findsNothing);
    });

    testWidgets('pinned rows and columns', (WidgetTester tester) async {
      // Just pinned rows
      final verticalController = ScrollController();
      final horizontalController = ScrollController();
      addTearDown(() {
        verticalController.dispose();
        horizontalController.dispose();
      });
      Widget tableView = TableView.builder(
        // Pin scrollCacheExtent so assertions do not depend on the framework default.
        scrollCacheExtent: const ScrollCacheExtent.pixels(250.0),
        rowCount: 50,
        pinnedRowCount: 1,
        columnCount: 50,
        columnBuilder: (_) => span,
        rowBuilder: (_) => span,
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: SizedBox.square(
              dimension: 100,
              child: Text('Row: ${vicinity.row} Column: ${vicinity.column}'),
            ),
          );
        },
        verticalDetails: ScrollableDetails.vertical(controller: verticalController),
        horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();
      expect(verticalController.position.pixels, 0.0);
      expect(horizontalController.position.pixels, 0.0);
      expect(find.text('Row: 0 Column: 0'), findsOneWidget);
      expect(find.text('Row: 1 Column: 0'), findsOneWidget);
      expect(find.text('Row: 0 Column: 1'), findsOneWidget);
      expect(find.text('Row: 1 Column: 1'), findsOneWidget);
      // Within the cacheExtent
      expect(find.text('Row: 6 Column: 0'), findsOneWidget);
      expect(find.text('Row: 7 Column: 0'), findsOneWidget);
      expect(find.text('Row: 0 Column: 8'), findsOneWidget);
      expect(find.text('Row: 1 Column: 8'), findsOneWidget);
      // Outside of the cacheExtent
      expect(find.text('Row: 10 Column: 10'), findsNothing);
      expect(find.text('Row: 11 Column: 10'), findsNothing);
      expect(find.text('Row: 10 Column: 11'), findsNothing);
      expect(find.text('Row: 11 Column: 11'), findsNothing);

      // Let's scroll!
      verticalController.jumpTo(verticalController.position.maxScrollExtent);
      await tester.pump();
      expect(verticalController.position.pixels, 4400.0);
      expect(horizontalController.position.pixels, 0.0);
      expect(find.text('Row: 49 Column: 0'), findsOneWidget);
      expect(find.text('Row: 48 Column: 0'), findsOneWidget);
      expect(find.text('Row: 49 Column: 1'), findsOneWidget);
      expect(find.text('Row: 48 Column: 1'), findsOneWidget);
      // Within the CacheExtent
      expect(find.text('Row: 49 Column: 8'), findsOneWidget);
      expect(find.text('Row: 48 Column: 9'), findsOneWidget);
      // Not around unless pinned.
      expect(find.text('Row: 0 Column: 0'), findsOneWidget); // Pinned row
      expect(find.text('Row: 1 Column: 0'), findsNothing);
      expect(find.text('Row: 0 Column: 1'), findsOneWidget); // Pinned row
      expect(find.text('Row: 1 Column: 1'), findsNothing);

      // Let's scroll some more!
      horizontalController.jumpTo(verticalController.position.maxScrollExtent);
      await tester.pump();
      expect(verticalController.position.pixels, 4400.0);
      expect(horizontalController.position.pixels, 4400.0);
      expect(find.text('Row: 49 Column: 49'), findsOneWidget);
      expect(find.text('Row: 48 Column: 49'), findsOneWidget);
      expect(find.text('Row: 49 Column: 48'), findsOneWidget);
      expect(find.text('Row: 48 Column: 48'), findsOneWidget);
      // Nothing within the CacheExtent
      expect(find.text('Row: 50 Column: 50'), findsNothing);
      expect(find.text('Row: 51 Column: 51'), findsNothing);
      // Not around unless pinned.
      expect(find.text('Row: 0 Column: 49'), findsOneWidget); // Pinned row
      expect(find.text('Row: 1 Column: 49'), findsNothing);
      expect(find.text('Row: 0 Column: 48'), findsOneWidget); // Pinned row
      expect(find.text('Row: 1 Column: 48'), findsNothing);

      // Just pinned columns
      verticalController.jumpTo(0.0);
      horizontalController.jumpTo(0.0);
      tableView = TableView.builder(
        // Pin scrollCacheExtent so assertions do not depend on the framework default.
        scrollCacheExtent: const ScrollCacheExtent.pixels(250.0),
        rowCount: 50,
        pinnedColumnCount: 1,
        columnCount: 50,
        columnBuilder: (_) => span,
        rowBuilder: (_) => span,
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: SizedBox.square(
              dimension: 100,
              child: Text('Row: ${vicinity.row} Column: ${vicinity.column}'),
            ),
          );
        },
        verticalDetails: ScrollableDetails.vertical(controller: verticalController),
        horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();
      expect(verticalController.position.pixels, 0.0);
      expect(horizontalController.position.pixels, 0.0);
      expect(find.text('Row: 0 Column: 0'), findsOneWidget);
      expect(find.text('Row: 1 Column: 0'), findsOneWidget);
      expect(find.text('Row: 0 Column: 1'), findsOneWidget);
      expect(find.text('Row: 1 Column: 1'), findsOneWidget);
      // Within the cacheExtent
      expect(find.text('Row: 6 Column: 0'), findsOneWidget);
      expect(find.text('Row: 7 Column: 0'), findsOneWidget);
      expect(find.text('Row: 0 Column: 8'), findsOneWidget);
      expect(find.text('Row: 1 Column: 9'), findsOneWidget);
      // Outside of the cacheExtent
      expect(find.text('Row: 10 Column: 10'), findsNothing);
      expect(find.text('Row: 11 Column: 10'), findsNothing);
      expect(find.text('Row: 10 Column: 11'), findsNothing);
      expect(find.text('Row: 11 Column: 11'), findsNothing);

      // Let's scroll!
      verticalController.jumpTo(verticalController.position.maxScrollExtent);
      await tester.pump();
      expect(verticalController.position.pixels, 4400.0);
      expect(horizontalController.position.pixels, 0.0);
      expect(find.text('Row: 49 Column: 0'), findsOneWidget);
      expect(find.text('Row: 48 Column: 0'), findsOneWidget);
      expect(find.text('Row: 49 Column: 1'), findsOneWidget);
      expect(find.text('Row: 48 Column: 1'), findsOneWidget);
      // Within the CacheExtent
      expect(find.text('Row: 49 Column: 8'), findsOneWidget);
      expect(find.text('Row: 48 Column: 9'), findsOneWidget);
      // Not around unless pinned.
      expect(find.text('Row: 49 Column: 0'), findsOneWidget); // Pinned column
      expect(find.text('Row: 48 Column: 0'), findsOneWidget); // Pinned column
      expect(find.text('Row: 0 Column: 1'), findsNothing);
      expect(find.text('Row: 1 Column: 1'), findsNothing);

      // Let's scroll some more!
      horizontalController.jumpTo(verticalController.position.maxScrollExtent);
      await tester.pump();
      expect(verticalController.position.pixels, 4400.0);
      expect(horizontalController.position.pixels, 4400.0);
      expect(find.text('Row: 49 Column: 49'), findsOneWidget);
      expect(find.text('Row: 48 Column: 49'), findsOneWidget);
      expect(find.text('Row: 49 Column: 48'), findsOneWidget);
      expect(find.text('Row: 48 Column: 48'), findsOneWidget);
      // Nothing within the CacheExtent
      expect(find.text('Row: 50 Column: 50'), findsNothing);
      expect(find.text('Row: 51 Column: 51'), findsNothing);
      // Not around.
      expect(find.text('Row: 49 Column: 0'), findsOneWidget); // Pinned column
      expect(find.text('Row: 48 Column: 0'), findsOneWidget); // Pinned column
      expect(find.text('Row: 0 Column: 1'), findsNothing);
      expect(find.text('Row: 1 Column: 1'), findsNothing);

      // Both
      verticalController.jumpTo(0.0);
      horizontalController.jumpTo(0.0);
      tableView = TableView.builder(
        // Pin scrollCacheExtent so assertions do not depend on the framework default.
        scrollCacheExtent: const ScrollCacheExtent.pixels(250.0),
        rowCount: 50,
        pinnedColumnCount: 1,
        pinnedRowCount: 1,
        columnCount: 50,
        columnBuilder: (_) => span,
        rowBuilder: (_) => span,
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: SizedBox.square(
              dimension: 100,
              child: Text('Row: ${vicinity.row} Column: ${vicinity.column}'),
            ),
          );
        },
        verticalDetails: ScrollableDetails.vertical(controller: verticalController),
        horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();
      expect(verticalController.position.pixels, 0.0);
      expect(horizontalController.position.pixels, 0.0);
      expect(find.text('Row: 0 Column: 0'), findsOneWidget);
      expect(find.text('Row: 1 Column: 0'), findsOneWidget);
      expect(find.text('Row: 0 Column: 1'), findsOneWidget);
      expect(find.text('Row: 1 Column: 1'), findsOneWidget);
      // Within the cacheExtent
      expect(find.text('Row: 7 Column: 0'), findsOneWidget);
      expect(find.text('Row: 6 Column: 0'), findsOneWidget);
      expect(find.text('Row: 0 Column: 8'), findsOneWidget);
      expect(find.text('Row: 1 Column: 9'), findsOneWidget);
      // Outside of the cacheExtent
      expect(find.text('Row: 10 Column: 10'), findsNothing);
      expect(find.text('Row: 11 Column: 10'), findsNothing);
      expect(find.text('Row: 10 Column: 11'), findsNothing);
      expect(find.text('Row: 11 Column: 11'), findsNothing);

      // Let's scroll!
      verticalController.jumpTo(verticalController.position.maxScrollExtent);
      await tester.pump();
      expect(verticalController.position.pixels, 4400.0);
      expect(horizontalController.position.pixels, 0.0);
      expect(find.text('Row: 49 Column: 0'), findsOneWidget);
      expect(find.text('Row: 48 Column: 0'), findsOneWidget);
      expect(find.text('Row: 49 Column: 1'), findsOneWidget);
      expect(find.text('Row: 48 Column: 1'), findsOneWidget);
      // Within the CacheExtent
      expect(find.text('Row: 49 Column: 8'), findsOneWidget);
      expect(find.text('Row: 48 Column: 9'), findsOneWidget);
      // Not around unless pinned.
      expect(find.text('Row: 0 Column: 0'), findsOneWidget); // Pinned
      expect(find.text('Row: 48 Column: 0'), findsOneWidget); // Pinned
      expect(find.text('Row: 0 Column: 1'), findsOneWidget); // Pinned
      expect(find.text('Row: 1 Column: 1'), findsNothing);

      // Let's scroll some more!
      horizontalController.jumpTo(verticalController.position.maxScrollExtent);
      await tester.pump();
      expect(verticalController.position.pixels, 4400.0);
      expect(horizontalController.position.pixels, 4400.0);
      expect(find.text('Row: 49 Column: 49'), findsOneWidget);
      expect(find.text('Row: 48 Column: 49'), findsOneWidget);
      expect(find.text('Row: 49 Column: 48'), findsOneWidget);
      expect(find.text('Row: 48 Column: 48'), findsOneWidget);
      // Nothing within the CacheExtent
      expect(find.text('Row: 50 Column: 50'), findsNothing);
      expect(find.text('Row: 51 Column: 51'), findsNothing);
      // Not around unless pinned.
      expect(find.text('Row: 0 Column: 0'), findsOneWidget); // Pinned
      expect(find.text('Row: 49 Column: 0'), findsOneWidget); // Pinned
      expect(find.text('Row: 0 Column: 49'), findsOneWidget); // Pinned
      expect(find.text('Row: 1 Column: 1'), findsNothing);
    });

    testWidgets('only paints visible cells', (WidgetTester tester) async {
      final verticalController = ScrollController();
      final horizontalController = ScrollController();
      addTearDown(() {
        verticalController.dispose();
        horizontalController.dispose();
      });
      final Widget tableView = TableView.builder(
        // Pin scrollCacheExtent so assertions do not depend on the framework default.
        scrollCacheExtent: const ScrollCacheExtent.pixels(250.0),
        rowCount: 50,
        columnCount: 50,
        columnBuilder: (_) => span,
        rowBuilder: (_) => span,
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: SizedBox.square(
              dimension: 100,
              child: Text('Row: ${vicinity.row} Column: ${vicinity.column}'),
            ),
          );
        },
        verticalDetails: ScrollableDetails.vertical(controller: verticalController),
        horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();

      bool cellNeedsPaint(String cell) {
        return find.text(cell).evaluate().first.renderObject!.debugNeedsPaint;
      }

      expect(cellNeedsPaint('Row: 0 Column: 0'), isFalse);
      expect(cellNeedsPaint('Row: 0 Column: 1'), isFalse);
      expect(cellNeedsPaint('Row: 0 Column: 2'), isFalse);
      expect(cellNeedsPaint('Row: 0 Column: 3'), isFalse);
      expect(cellNeedsPaint('Row: 0 Column: 4'), isFalse);
      expect(cellNeedsPaint('Row: 0 Column: 5'), isFalse);
      expect(cellNeedsPaint('Row: 0 Column: 6'), isFalse);
      expect(cellNeedsPaint('Row: 0 Column: 7'), isFalse);
      expect(cellNeedsPaint('Row: 0 Column: 8'), isTrue); // cacheExtent
      expect(cellNeedsPaint('Row: 0 Column: 9'), isTrue); // cacheExtent
      expect(cellNeedsPaint('Row: 0 Column: 10'), isTrue); // cacheExtent
      expect(find.text('Row: 0 Column: 11'), findsNothing); // outside of cacheExtent

      expect(cellNeedsPaint('Row: 1 Column: 0'), isFalse);
      expect(cellNeedsPaint('Row: 2 Column: 0'), isFalse);
      expect(cellNeedsPaint('Row: 3 Column: 0'), isFalse);
      expect(cellNeedsPaint('Row: 4 Column: 0'), isFalse);
      expect(cellNeedsPaint('Row: 5 Column: 0'), isFalse);
      expect(cellNeedsPaint('Row: 6 Column: 0'), isTrue); // cacheExtent
      expect(cellNeedsPaint('Row: 7 Column: 0'), isTrue); // cacheExtent
      expect(cellNeedsPaint('Row: 8 Column: 0'), isTrue); // cacheExtent
      expect(find.text('Row: 9 Column: 0'), findsNothing); // outside of cacheExtent

      // Check a couple other cells
      expect(cellNeedsPaint('Row: 5 Column: 7'), isFalse); // last visible cell
      expect(cellNeedsPaint('Row: 6 Column: 7'), isTrue); // also in cacheExtent
      expect(cellNeedsPaint('Row: 5 Column: 8'), isTrue); // also in cacheExtent
      expect(cellNeedsPaint('Row: 6 Column: 8'), isTrue); // also in cacheExtent
    });

    testWidgets('paints decorations in correct order', (WidgetTester tester) async {
      var tableView = TableView.builder(
        rowCount: 2,
        columnCount: 2,
        columnBuilder: (int index) => TableSpan(
          extent: const FixedTableSpanExtent(200.0),
          padding: index == 0 ? const TableSpanPadding(trailing: 10) : null,
          foregroundDecoration: TableSpanDecoration(
            consumeSpanPadding: false,
            borderRadius: BorderRadius.circular(10.0),
            border: const TableSpanBorder(trailing: BorderSide(color: Colors.orange, width: 3)),
          ),
          backgroundDecoration: TableSpanDecoration(
            // consumePadding true by default
            color: index.isEven ? Colors.red : null,
            borderRadius: BorderRadius.circular(30.0),
          ),
        ),
        rowBuilder: (int index) => TableSpan(
          extent: const FixedTableSpanExtent(200.0),
          padding: index == 1 ? const TableSpanPadding(leading: 10) : null,
          foregroundDecoration: TableSpanDecoration(
            // consumePadding true by default
            borderRadius: BorderRadius.circular(30.0),
            border: const TableSpanBorder(leading: BorderSide(color: Colors.green, width: 3)),
          ),
          backgroundDecoration: TableSpanDecoration(
            color: index.isOdd ? Colors.blue : null,
            borderRadius: BorderRadius.circular(30.0),
            consumeSpanPadding: false,
          ),
        ),
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: Container(height: 200, width: 200, color: Colors.grey.withValues(alpha: 0.5)),
          );
        },
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();
      expect(
        find.byType(TableViewport),
        paints
          // background row
          ..rrect(
            rrect: RRect.fromRectAndRadius(
              const Rect.fromLTRB(0.0, 210.0, 410.0, 410.0),
              const Radius.circular(30.0),
            ),
            color: const Color(0xff2196f3),
          )
          // background column
          ..rrect(
            rrect: RRect.fromRectAndRadius(
              const Rect.fromLTRB(0.0, 0.0, 210.0, 410.0),
              const Radius.circular(30.0),
            ),
            color: const Color(0xfff44336),
          )
          // child at 0,0
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0), color: const Color(0x809e9e9e))
          // child at 0,1
          ..rect(
            rect: const Rect.fromLTRB(0.0, 210.0, 200.0, 410.0),
            color: const Color(0x809e9e9e),
          )
          // child at 1,0
          ..rect(
            rect: const Rect.fromLTRB(210.0, 0.0, 410.0, 200.0),
            color: const Color(0x809e9e9e),
          )
          // child at 1,1
          ..rect(
            rect: const Rect.fromLTRB(210.0, 210.0, 410.0, 410.0),
            color: const Color(0x809e9e9e),
          )
          // foreground row border (1)
          ..drrect(
            outer: RRect.fromRectAndRadius(
              const Rect.fromLTRB(0.0, 0.0, 410.0, 200.0),
              const Radius.circular(30.0),
            ),
            inner: RRect.fromLTRBAndCorners(
              0.0,
              3.0,
              410.0,
              200.0,
              topLeft: const Radius.elliptical(30.0, 27.0),
              topRight: const Radius.elliptical(30.0, 27.0),
              bottomRight: const Radius.circular(30.0),
              bottomLeft: const Radius.circular(30.0),
            ),
            color: const Color(0xff4caf50),
          )
          // foreground row border (2)
          ..drrect(
            outer: RRect.fromRectAndRadius(
              const Rect.fromLTRB(0.0, 200.0, 410.0, 410.0),
              const Radius.circular(30.0),
            ),
            inner: RRect.fromLTRBAndCorners(
              0.0,
              203.0,
              410.0,
              410.0,
              topLeft: const Radius.elliptical(30.0, 27.0),
              topRight: const Radius.elliptical(30.0, 27.0),
              bottomRight: const Radius.circular(30.0),
              bottomLeft: const Radius.circular(30.0),
            ),
            color: const Color(0xff4caf50),
          )
          // foreground column border (1)
          ..drrect(
            outer: RRect.fromRectAndRadius(
              const Rect.fromLTRB(0.0, 0.0, 200.0, 410.0),
              const Radius.circular(10.0),
            ),
            inner: RRect.fromLTRBAndCorners(
              0.0,
              0.0,
              197.0,
              410.0,
              topLeft: const Radius.circular(10.0),
              topRight: const Radius.elliptical(7.0, 10.0),
              bottomRight: const Radius.elliptical(7.0, 10.0),
              bottomLeft: const Radius.circular(10.0),
            ),
            color: const Color(0xffff9800),
          )
          // foreground column border (2)
          ..drrect(
            outer: RRect.fromRectAndRadius(
              const Rect.fromLTRB(210.0, 0.0, 410.0, 410.0),
              const Radius.circular(10.0),
            ),
            inner: RRect.fromLTRBAndCorners(
              210.0,
              0.0,
              407.0,
              410.0,
              topLeft: const Radius.circular(10.0),
              topRight: const Radius.elliptical(7.0, 10.0),
              bottomRight: const Radius.elliptical(7.0, 10.0),
              bottomLeft: const Radius.circular(10.0),
            ),
            color: const Color(0xffff9800),
          ),
      );

      // Switch main axis
      tableView = TableView.builder(
        mainAxis: Axis.horizontal,
        rowCount: 2,
        columnCount: 2,
        columnBuilder: (int index) => TableSpan(
          extent: const FixedTableSpanExtent(200.0),
          foregroundDecoration: const TableSpanDecoration(
            border: TableSpanBorder(trailing: BorderSide(color: Colors.orange, width: 3)),
          ),
          backgroundDecoration: TableSpanDecoration(color: index.isEven ? Colors.red : null),
        ),
        rowBuilder: (int index) => TableSpan(
          extent: const FixedTableSpanExtent(200.0),
          foregroundDecoration: const TableSpanDecoration(
            border: TableSpanBorder(leading: BorderSide(color: Colors.green, width: 3)),
          ),
          backgroundDecoration: TableSpanDecoration(color: index.isOdd ? Colors.blue : null),
        ),
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: Container(height: 200, width: 200, color: Colors.grey.withValues(alpha: 0.5)),
          );
        },
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();
      expect(
        find.byType(TableViewport),
        paints
          // background column goes first this time
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 400.0), color: const Color(0xfff44336))
          // background row
          ..rect(
            rect: const Rect.fromLTRB(0.0, 200.0, 400.0, 400.0),
            color: const Color(0xff2196f3),
          )
          // child at 0,0
          ..rect(rect: const Rect.fromLTRB(0.0, 0.0, 200.0, 200.0), color: const Color(0x809e9e9e))
          // child at 1,0
          ..rect(
            rect: const Rect.fromLTRB(0.0, 200.0, 200.0, 400.0),
            color: const Color(0x809e9e9e),
          )
          // child at 0,1
          ..rect(
            rect: const Rect.fromLTRB(200.0, 0.0, 400.0, 200.0),
            color: const Color(0x809e9e9e),
          )
          // child at 1,1
          ..rect(
            rect: const Rect.fromLTRB(200.0, 200.0, 400.0, 400.0),
            color: const Color(0x809e9e9e),
          )
          // foreground column border (1)
          ..path(
            includes: <Offset>[
              const Offset(200.0, 0.0),
              const Offset(200.0, 200.0),
              const Offset(200.0, 400.0),
            ],
            color: const Color(0xffff9800),
          )
          // foreground column border (2)
          ..path(
            includes: <Offset>[
              const Offset(400.0, 0.0),
              const Offset(400.0, 200.0),
              const Offset(400.0, 400.0),
            ],
            color: const Color(0xffff9800),
          )
          // foreground row border
          ..path(
            includes: <Offset>[Offset.zero, const Offset(200.0, 0.0), const Offset(400.0, 0.0)],
            color: const Color(0xff4caf50),
          )
          // foreground row border(2)
          ..path(
            includes: <Offset>[
              const Offset(0.0, 200.0),
              const Offset(200.0, 200.0),
              const Offset(400.0, 200.0),
            ],
            color: const Color(0xff4caf50),
          ),
      );
    });

    testWidgets('child paint rects are correct when reversed and pinned', (
      WidgetTester tester,
    ) async {
      // Both reversed - Regression test for https://github.com/flutter/flutter/issues/135386
      var tableView = TableView.builder(
        verticalDetails: const ScrollableDetails.vertical(reverse: true),
        horizontalDetails: const ScrollableDetails.horizontal(reverse: true),
        rowCount: 2,
        pinnedRowCount: 1,
        columnCount: 2,
        pinnedColumnCount: 1,
        columnBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(200.0)),
        rowBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(200.0)),
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: Container(height: 200, width: 200, color: Colors.grey.withValues(alpha: 0.5)),
          );
        },
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();
      // All children are painted in the right place
      expect(
        find.byType(TableViewport),
        paints
          ..rect(
            rect: const Rect.fromLTRB(400.0, 200.0, 600.0, 400.0),
            color: const Color(0x809e9e9e),
          )
          ..rect(
            rect: const Rect.fromLTRB(600.0, 200.0, 800.0, 400.0),
            color: const Color(0x809e9e9e),
          )
          ..rect(
            rect: const Rect.fromLTRB(400.0, 400.0, 600.0, 600.0),
            color: const Color(0x809e9e9e),
          )
          ..rect(
            rect: const Rect.fromLTRB(600.0, 400.0, 800.0, 600.0),
            color: const Color(0x809e9e9e),
          ),
      );

      // Only one axis reversed - Regression test for https://github.com/flutter/flutter/issues/136897
      tableView = TableView.builder(
        horizontalDetails: const ScrollableDetails.horizontal(reverse: true),
        rowCount: 2,
        pinnedRowCount: 1,
        columnCount: 2,
        pinnedColumnCount: 1,
        columnBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(200.0)),
        rowBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(200.0)),
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: Container(height: 200, width: 200, color: Colors.grey.withValues(alpha: 0.5)),
          );
        },
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();
      expect(
        find.byType(TableViewport),
        paints
          ..rect(
            rect: const Rect.fromLTRB(400.0, 200.0, 600.0, 400.0),
            color: const Color(0x809e9e9e),
          )
          ..rect(
            rect: const Rect.fromLTRB(600.0, 200.0, 800.0, 400.0),
            color: const Color(0x809e9e9e),
          )
          ..rect(
            rect: const Rect.fromLTRB(400.0, 0.0, 600.0, 200.0),
            color: const Color(0x809e9e9e),
          )
          ..rect(
            rect: const Rect.fromLTRB(600.0, 0.0, 800.0, 200.0),
            color: const Color(0x809e9e9e),
          ),
      );
    });

    testWidgets('mouse handling', (WidgetTester tester) async {
      var enterCounter = 0;
      var exitCounter = 0;
      final tableView = TableView.builder(
        rowCount: 50,
        columnCount: 50,
        columnBuilder: (_) => span,
        rowBuilder: (int index) => index.isEven
            ? getMouseTrackingSpan(
                index,
                onEnter: (_) => enterCounter++,
                onExit: (_) => exitCounter++,
              )
            : span,
        cellBuilder: (_, TableVicinity vicinity) {
          return TableViewCell(
            child: SizedBox.square(
              dimension: 100,
              child: Text('Row: ${vicinity.row} Column: ${vicinity.column}'),
            ),
          );
        },
      );

      await tester.pumpWidget(MaterialApp(home: tableView));
      await tester.pumpAndSettle();
      // Even rows will respond to mouse, odd will not
      final Offset evenRow = tester.getCenter(find.text('Row: 2 Column: 2'));
      final Offset oddRow = tester.getCenter(find.text('Row: 3 Column: 2'));
      final TestGesture gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: oddRow);
      expect(enterCounter, 0);
      expect(exitCounter, 0);
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.basic,
      );
      await gesture.moveTo(evenRow);
      await tester.pumpAndSettle();
      expect(enterCounter, 1);
      expect(exitCounter, 0);
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.cell,
      );
      await gesture.moveTo(oddRow);
      await tester.pumpAndSettle();
      expect(enterCounter, 1);
      expect(exitCounter, 1);
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.basic,
      );
      await gesture.removePointer();
    });

    testWidgets('Calling setState within onEnter does not cause a loop of onExit/onEnter', (
      WidgetTester tester,
    ) async {
      // Regression test for https://github.com/flutter/flutter/issues/147614
      var enterCounter = 0;
      var exitCounter = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (BuildContext context, StateSetter setState) {
                return TableView.builder(
                  columnCount: 1,
                  rowCount: 1,
                  columnBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(100)),
                  rowBuilder: (int index) => TableSpan(
                    extent: const FixedTableSpanExtent(100),
                    onEnter: (_) {
                      enterCounter++;
                      setState(() {});
                    },
                    onExit: (_) {
                      exitCounter++;
                    },
                  ),
                  cellBuilder: (BuildContext context, TableVicinity vicinity) {
                    return const TableViewCell(child: SizedBox.square(dimension: 100));
                  },
                );
              },
            ),
          ),
        ),
      );

      // Initial state
      expect(enterCounter, 0);
      expect(exitCounter, 0);

      // Move mouse to the center of the first row (0,0)
      final TestGesture gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: const Offset(50, 50));
      await tester.pump();

      // Should have entered once
      expect(enterCounter, 1);
      expect(exitCounter, 0);

      // Pump again to see if it triggers again
      await tester.pump();

      expect(exitCounter, 0, reason: 'Should not have exited');
      expect(enterCounter, 1, reason: 'Should not have re-entered');

      await gesture.removePointer();
    });

    group('Merged pinned cells layout', () {
      // Regression tests for https://github.com/flutter/flutter/issues/143526
      // These tests all use the same collection of merged pinned cells in a
      // variety of combinations.
      final bothMerged = <TableVicinity, ({int start, int span})>{
        TableVicinity.zero: (start: 0, span: 2),
        const TableVicinity(row: 1, column: 0): (start: 0, span: 2),
        const TableVicinity(row: 0, column: 1): (start: 0, span: 2),
        const TableVicinity(row: 1, column: 1): (start: 0, span: 2),
      };

      final rowMerged = <TableVicinity, ({int start, int span})>{
        const TableVicinity(row: 2, column: 0): (start: 2, span: 2),
        const TableVicinity(row: 3, column: 0): (start: 2, span: 2),
        const TableVicinity(row: 4, column: 1): (start: 4, span: 3),
        const TableVicinity(row: 5, column: 1): (start: 4, span: 3),
        const TableVicinity(row: 6, column: 1): (start: 4, span: 3),
      };

      final columnMerged = <TableVicinity, ({int start, int span})>{
        const TableVicinity(row: 0, column: 2): (start: 2, span: 2),
        const TableVicinity(row: 0, column: 3): (start: 2, span: 2),
        const TableVicinity(row: 1, column: 4): (start: 4, span: 3),
        const TableVicinity(row: 1, column: 5): (start: 4, span: 3),
        const TableVicinity(row: 1, column: 6): (start: 4, span: 3),
      };
      const span = TableSpan(extent: FixedTableSpanExtent(75));

      testWidgets('Normal axes', (WidgetTester tester) async {
        final verticalController = ScrollController();
        final horizontalController = ScrollController();
        addTearDown(() {
          verticalController.dispose();
          horizontalController.dispose();
        });
        final Widget tableView = TableView.builder(
          verticalDetails: ScrollableDetails.vertical(controller: verticalController),
          horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
          columnCount: 20,
          rowCount: 20,
          pinnedRowCount: 2,
          pinnedColumnCount: 2,
          columnBuilder: (_) => span,
          rowBuilder: (_) => span,
          cellBuilder: (_, TableVicinity vicinity) {
            return TableViewCell(
              columnMergeStart: bothMerged[vicinity]?.start ?? columnMerged[vicinity]?.start,
              columnMergeSpan: bothMerged[vicinity]?.span ?? columnMerged[vicinity]?.span,
              rowMergeStart: bothMerged[vicinity]?.start ?? rowMerged[vicinity]?.start,
              rowMergeSpan: bothMerged[vicinity]?.span ?? rowMerged[vicinity]?.span,
              child: Text(
                'R${bothMerged[vicinity]?.start ?? rowMerged[vicinity]?.start ?? vicinity.row}:'
                'C${bothMerged[vicinity]?.start ?? columnMerged[vicinity]?.start ?? vicinity.column}',
              ),
            );
          },
        );
        await tester.pumpWidget(MaterialApp(home: tableView));
        await tester.pumpAndSettle();

        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTWH(0.0, 0.0, 150.0, 150.0));
        expect(tester.getRect(find.text('R0:C2')), const Rect.fromLTWH(150.0, 0.0, 150.0, 75.0));
        expect(tester.getRect(find.text('R1:C4')), const Rect.fromLTWH(300.0, 75.0, 225.0, 75.0));
        expect(tester.getRect(find.text('R2:C0')), const Rect.fromLTWH(0.0, 150.0, 75.0, 150.0));
        expect(tester.getRect(find.text('R4:C1')), const Rect.fromLTWH(75.0, 300.0, 75.0, 225.0));

        verticalController.jumpTo(10.0);
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 10.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTWH(0.0, 0.0, 150.0, 150.0));
        expect(tester.getRect(find.text('R0:C2')), const Rect.fromLTWH(150.0, 0.0, 150.0, 75.0));
        expect(tester.getRect(find.text('R1:C4')), const Rect.fromLTWH(300.0, 75.0, 225.0, 75.0));
        expect(tester.getRect(find.text('R2:C0')), const Rect.fromLTWH(0.0, 140.0, 75.0, 150.0));
        expect(tester.getRect(find.text('R4:C1')), const Rect.fromLTWH(75.0, 290.0, 75.0, 225.0));

        horizontalController.jumpTo(10.0);
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 10.0);
        expect(horizontalController.position.pixels, 10.0);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTWH(0.0, 0.0, 150.0, 150.0));
        expect(tester.getRect(find.text('R0:C2')), const Rect.fromLTWH(140.0, 0.0, 150.0, 75.0));
        expect(tester.getRect(find.text('R1:C4')), const Rect.fromLTWH(290.0, 75.0, 225.0, 75.0));
        expect(tester.getRect(find.text('R2:C0')), const Rect.fromLTWH(0.0, 140.0, 75.0, 150.0));
        expect(tester.getRect(find.text('R4:C1')), const Rect.fromLTWH(75.0, 290.0, 75.0, 225.0));
      });

      testWidgets('Vertical reversed', (WidgetTester tester) async {
        final verticalController = ScrollController();
        final horizontalController = ScrollController();
        addTearDown(() {
          verticalController.dispose();
          horizontalController.dispose();
        });
        final Widget tableView = TableView.builder(
          verticalDetails: ScrollableDetails.vertical(
            reverse: true,
            controller: verticalController,
          ),
          horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
          columnCount: 20,
          rowCount: 20,
          pinnedRowCount: 2,
          pinnedColumnCount: 2,
          columnBuilder: (_) => span,
          rowBuilder: (_) => span,
          cellBuilder: (_, TableVicinity vicinity) {
            return TableViewCell(
              columnMergeStart: bothMerged[vicinity]?.start ?? columnMerged[vicinity]?.start,
              columnMergeSpan: bothMerged[vicinity]?.span ?? columnMerged[vicinity]?.span,
              rowMergeStart: bothMerged[vicinity]?.start ?? rowMerged[vicinity]?.start,
              rowMergeSpan: bothMerged[vicinity]?.span ?? rowMerged[vicinity]?.span,
              child: Text(
                'R${bothMerged[vicinity]?.start ?? rowMerged[vicinity]?.start ?? vicinity.row}:'
                'C${bothMerged[vicinity]?.start ?? columnMerged[vicinity]?.start ?? vicinity.column}',
              ),
            );
          },
        );
        await tester.pumpWidget(MaterialApp(home: tableView));
        await tester.pumpAndSettle();

        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTWH(0.0, 450.0, 150.0, 150.0));
        expect(tester.getRect(find.text('R0:C2')), const Rect.fromLTWH(150.0, 525.0, 150.0, 75.0));
        expect(tester.getRect(find.text('R1:C4')), const Rect.fromLTWH(300.0, 450.0, 225.0, 75.0));
        expect(tester.getRect(find.text('R2:C0')), const Rect.fromLTWH(0.0, 300.0, 75.0, 150.0));
        expect(tester.getRect(find.text('R4:C1')), const Rect.fromLTWH(75.0, 75.0, 75.0, 225.0));

        verticalController.jumpTo(10.0);
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 10.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTWH(0.0, 450.0, 150.0, 150.0));
        expect(tester.getRect(find.text('R0:C2')), const Rect.fromLTWH(150.0, 525.0, 150.0, 75.0));
        expect(tester.getRect(find.text('R1:C4')), const Rect.fromLTWH(300.0, 450.0, 225.0, 75.0));
        expect(tester.getRect(find.text('R2:C0')), const Rect.fromLTWH(0.0, 310.0, 75.0, 150.0));
        expect(tester.getRect(find.text('R4:C1')), const Rect.fromLTWH(75.0, 85.0, 75.0, 225.0));

        horizontalController.jumpTo(10.0);
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 10.0);
        expect(horizontalController.position.pixels, 10.0);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTWH(0.0, 450.0, 150.0, 150.0));
        expect(tester.getRect(find.text('R0:C2')), const Rect.fromLTWH(140.0, 525.0, 150.0, 75.0));
        expect(tester.getRect(find.text('R1:C4')), const Rect.fromLTWH(290.0, 450.0, 225.0, 75.0));
        expect(tester.getRect(find.text('R2:C0')), const Rect.fromLTWH(0.0, 310.0, 75.0, 150.0));
        expect(tester.getRect(find.text('R4:C1')), const Rect.fromLTWH(75.0, 85.0, 75.0, 225.0));
      });

      testWidgets('Horizontal reversed', (WidgetTester tester) async {
        final verticalController = ScrollController();
        final horizontalController = ScrollController();
        addTearDown(() {
          verticalController.dispose();
          horizontalController.dispose();
        });
        final Widget tableView = TableView.builder(
          verticalDetails: ScrollableDetails.vertical(controller: verticalController),
          horizontalDetails: ScrollableDetails.horizontal(
            reverse: true,
            controller: horizontalController,
          ),
          columnCount: 20,
          rowCount: 20,
          pinnedRowCount: 2,
          pinnedColumnCount: 2,
          columnBuilder: (_) => span,
          rowBuilder: (_) => span,
          cellBuilder: (_, TableVicinity vicinity) {
            return TableViewCell(
              columnMergeStart: bothMerged[vicinity]?.start ?? columnMerged[vicinity]?.start,
              columnMergeSpan: bothMerged[vicinity]?.span ?? columnMerged[vicinity]?.span,
              rowMergeStart: bothMerged[vicinity]?.start ?? rowMerged[vicinity]?.start,
              rowMergeSpan: bothMerged[vicinity]?.span ?? rowMerged[vicinity]?.span,
              child: Text(
                'R${bothMerged[vicinity]?.start ?? rowMerged[vicinity]?.start ?? vicinity.row}:'
                'C${bothMerged[vicinity]?.start ?? columnMerged[vicinity]?.start ?? vicinity.column}',
              ),
            );
          },
        );
        await tester.pumpWidget(MaterialApp(home: tableView));
        await tester.pumpAndSettle();

        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTWH(650.0, 0.0, 150.0, 150.0));
        expect(tester.getRect(find.text('R0:C2')), const Rect.fromLTWH(500.0, 0.0, 150.0, 75.0));
        expect(tester.getRect(find.text('R1:C4')), const Rect.fromLTWH(275.0, 75.0, 225.0, 75.0));
        expect(tester.getRect(find.text('R2:C0')), const Rect.fromLTWH(725.0, 150.0, 75.0, 150.0));
        expect(tester.getRect(find.text('R4:C1')), const Rect.fromLTWH(650.0, 300.0, 75.0, 225.0));

        verticalController.jumpTo(10.0);
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 10.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTWH(650.0, 0.0, 150.0, 150.0));
        expect(tester.getRect(find.text('R0:C2')), const Rect.fromLTWH(500.0, 0.0, 150.0, 75.0));
        expect(tester.getRect(find.text('R1:C4')), const Rect.fromLTWH(275.0, 75.0, 225.0, 75.0));
        expect(tester.getRect(find.text('R2:C0')), const Rect.fromLTWH(725.0, 140.0, 75.0, 150.0));
        expect(tester.getRect(find.text('R4:C1')), const Rect.fromLTWH(650.0, 290.0, 75.0, 225.0));

        horizontalController.jumpTo(10.0);
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 10.0);
        expect(horizontalController.position.pixels, 10.0);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTWH(650.0, 0.0, 150.0, 150.0));
        expect(tester.getRect(find.text('R0:C2')), const Rect.fromLTWH(510.0, 0.0, 150.0, 75.0));
        expect(tester.getRect(find.text('R1:C4')), const Rect.fromLTWH(285.0, 75.0, 225.0, 75.0));
        expect(tester.getRect(find.text('R2:C0')), const Rect.fromLTWH(725.0, 140.0, 75.0, 150.0));
        expect(tester.getRect(find.text('R4:C1')), const Rect.fromLTWH(650.0, 290.0, 75.0, 225.0));
      });

      testWidgets('Both reversed', (WidgetTester tester) async {
        final verticalController = ScrollController();
        final horizontalController = ScrollController();
        addTearDown(() {
          verticalController.dispose();
          horizontalController.dispose();
        });
        final Widget tableView = TableView.builder(
          verticalDetails: ScrollableDetails.vertical(
            reverse: true,
            controller: verticalController,
          ),
          horizontalDetails: ScrollableDetails.horizontal(
            reverse: true,
            controller: horizontalController,
          ),
          columnCount: 20,
          rowCount: 20,
          pinnedRowCount: 2,
          pinnedColumnCount: 2,
          columnBuilder: (_) => span,
          rowBuilder: (_) => span,
          cellBuilder: (_, TableVicinity vicinity) {
            return TableViewCell(
              columnMergeStart: bothMerged[vicinity]?.start ?? columnMerged[vicinity]?.start,
              columnMergeSpan: bothMerged[vicinity]?.span ?? columnMerged[vicinity]?.span,
              rowMergeStart: bothMerged[vicinity]?.start ?? rowMerged[vicinity]?.start,
              rowMergeSpan: bothMerged[vicinity]?.span ?? rowMerged[vicinity]?.span,
              child: Text(
                'R${bothMerged[vicinity]?.start ?? rowMerged[vicinity]?.start ?? vicinity.row}:'
                'C${bothMerged[vicinity]?.start ?? columnMerged[vicinity]?.start ?? vicinity.column}',
              ),
            );
          },
        );
        await tester.pumpWidget(MaterialApp(home: tableView));
        await tester.pumpAndSettle();

        expect(verticalController.position.pixels, 0.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTWH(650.0, 450.0, 150.0, 150.0));
        expect(tester.getRect(find.text('R0:C2')), const Rect.fromLTWH(500.0, 525.0, 150.0, 75.0));
        expect(tester.getRect(find.text('R1:C4')), const Rect.fromLTWH(275.0, 450.0, 225.0, 75.0));
        expect(tester.getRect(find.text('R2:C0')), const Rect.fromLTWH(725.0, 300.0, 75.0, 150.0));
        expect(tester.getRect(find.text('R4:C1')), const Rect.fromLTWH(650.0, 75.0, 75.0, 225.0));

        verticalController.jumpTo(10.0);
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 10.0);
        expect(horizontalController.position.pixels, 0.0);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTWH(650.0, 450.0, 150.0, 150.0));
        expect(tester.getRect(find.text('R0:C2')), const Rect.fromLTWH(500.0, 525.0, 150.0, 75.0));
        expect(tester.getRect(find.text('R1:C4')), const Rect.fromLTWH(275.0, 450.0, 225.0, 75.0));
        expect(tester.getRect(find.text('R2:C0')), const Rect.fromLTWH(725.0, 310.0, 75.0, 150.0));
        expect(tester.getRect(find.text('R4:C1')), const Rect.fromLTWH(650.0, 85.0, 75.0, 225.0));

        horizontalController.jumpTo(10.0);
        await tester.pumpAndSettle();
        expect(verticalController.position.pixels, 10.0);
        expect(horizontalController.position.pixels, 10.0);
        expect(tester.getRect(find.text('R0:C0')), const Rect.fromLTWH(650.0, 450.0, 150.0, 150.0));
        expect(tester.getRect(find.text('R0:C2')), const Rect.fromLTWH(510.0, 525.0, 150.0, 75.0));
        expect(tester.getRect(find.text('R1:C4')), const Rect.fromLTWH(285.0, 450.0, 225.0, 75.0));
        expect(tester.getRect(find.text('R2:C0')), const Rect.fromLTWH(725.0, 310.0, 75.0, 150.0));
        expect(tester.getRect(find.text('R4:C1')), const Rect.fromLTWH(650.0, 85.0, 75.0, 225.0));
      });
    });
  });

  testWidgets('Merged unpinned cells following pinned cells are laid out correctly', (
    WidgetTester tester,
  ) async {
    final verticalController = ScrollController();
    final horizontalController = ScrollController();
    addTearDown(() {
      verticalController.dispose();
      horizontalController.dispose();
    });
    final mergedCell = <TableVicinity>{
      const TableVicinity(row: 2, column: 2),
      const TableVicinity(row: 3, column: 2),
      const TableVicinity(row: 2, column: 3),
      const TableVicinity(row: 3, column: 3),
    };
    final Widget tableView = TableView.builder(
      columnCount: 10,
      rowCount: 10,
      columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
      rowBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
      cellBuilder: (BuildContext context, TableVicinity vicinity) {
        if (mergedCell.contains(vicinity)) {
          return const TableViewCell(
            rowMergeStart: 2,
            rowMergeSpan: 2,
            columnMergeStart: 2,
            columnMergeSpan: 2,
            child: Text('Tile c: 2, r: 2'),
          );
        }
        return TableViewCell(child: Text('Tile c: ${vicinity.column}, r: ${vicinity.row}'));
      },
      pinnedRowCount: 1,
      pinnedColumnCount: 1,
      verticalDetails: ScrollableDetails.vertical(controller: verticalController),
      horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
    );
    await tester.pumpWidget(MaterialApp(home: tableView));
    await tester.pumpAndSettle();

    expect(verticalController.position.pixels, 0.0);
    expect(horizontalController.position.pixels, 0.0);
    expect(
      tester.getRect(find.text('Tile c: 2, r: 2')),
      const Rect.fromLTWH(200.0, 200.0, 200.0, 200.0),
    );

    verticalController.jumpTo(10.0);
    await tester.pumpAndSettle();
    expect(verticalController.position.pixels, 10.0);
    expect(horizontalController.position.pixels, 0.0);
    expect(
      tester.getRect(find.text('Tile c: 2, r: 2')),
      const Rect.fromLTWH(200.0, 190.0, 200.0, 200.0),
    );

    horizontalController.jumpTo(10.0);
    await tester.pumpAndSettle();
    expect(verticalController.position.pixels, 10.0);
    expect(horizontalController.position.pixels, 10.0);
    expect(
      tester.getRect(find.text('Tile c: 2, r: 2')),
      const Rect.fromLTWH(190.0, 190.0, 200.0, 200.0),
    );
  });

  testWidgets(
    'Merged cells should not unmerge when the first cell is overlaid by a pinned column',
    (WidgetTester tester) async {
      // Regression test for https://github.com/flutter/flutter/issues/174862
      final horizontalController = ScrollController();
      addTearDown(horizontalController.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 400,
              height: 400,
              child: TableView.builder(
                scrollCacheExtent: const ScrollCacheExtent.pixels(0.0),
                horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
                pinnedColumnCount: 1,
                columnCount: 10,
                rowCount: 10,
                columnBuilder: (int index) =>
                    TableSpan(extent: FixedTableSpanExtent(index == 0 ? 100 : 50)),
                rowBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(50)),
                cellBuilder: (BuildContext context, TableVicinity vicinity) {
                  final isColumn1 = vicinity.column == 1;
                  return TableViewCell(
                    columnMergeStart: isColumn1 ? 1 : null,
                    columnMergeSpan: isColumn1 ? 3 : null,
                    child: Center(child: Text('Cell ${vicinity.column},${vicinity.row}')),
                  );
                },
              ),
            ),
          ),
        ),
      );

      // Initially, column 1 is visible next to pinned column 0.
      expect(find.text('Cell 1,0'), findsOneWidget);
      // Column 2 and 3 should be part of the merge, so they are not built.
      expect(find.text('Cell 2,0'), findsNothing);
      expect(find.text('Cell 3,0'), findsNothing);

      // Scroll horizontally so that column 1 is entirely behind pinned column 0.
      // Pinned column 0 is 0 to 100.
      // Unpinned content starts at 100 (Column 1).
      // Scroll 100 pixels.
      // Content at 0 (start of column 1) moves to absolute 100 - 100 = 0.
      // Content at 50 (end of column 1) moves to absolute 100 + (50 - 100) = 50.
      // So column 1 (0 to 50) is entirely covered by pinned column 0.
      // Column 2 (50 to 100) is also covered.
      // Column 3 (100 to 150) is the first visible in unpinned area.
      horizontalController.jumpTo(100);
      await tester.pump();

      // With the fix, column 1 is still built because it is under the pinned area.
      // Since column 1 is built, its merge info is found and applied to columns 2 and 3.
      expect(find.text('Cell 1,0'), findsOneWidget);
      expect(find.text('Cell 2,0'), findsNothing);
      expect(find.text('Cell 3,0'), findsNothing);
    },
  );

  testWidgets('Merged cells should not unmerge when the first cell is overlaid by a pinned row', (
    WidgetTester tester,
  ) async {
    final verticalController = ScrollController();
    addTearDown(verticalController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 400,
            child: TableView.builder(
              scrollCacheExtent: const ScrollCacheExtent.pixels(0.0),
              verticalDetails: ScrollableDetails.vertical(controller: verticalController),
              pinnedRowCount: 1,
              columnCount: 10,
              rowCount: 10,
              columnBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(50)),
              rowBuilder: (int index) =>
                  TableSpan(extent: FixedTableSpanExtent(index == 0 ? 100 : 50)),
              cellBuilder: (BuildContext context, TableVicinity vicinity) {
                // Merged cell spanning rows 1, 2, and 3.
                final isRow1 = vicinity.row == 1;
                return TableViewCell(
                  rowMergeStart: isRow1 ? 1 : null,
                  rowMergeSpan: isRow1 ? 3 : null,
                  child: Center(child: Text('Cell ${vicinity.column},${vicinity.row}')),
                );
              },
            ),
          ),
        ),
      ),
    );

    // Initially, row 1 is visible below pinned row 0.
    expect(find.text('Cell 0,1'), findsOneWidget);
    expect(find.text('Cell 0,2'), findsNothing);
    expect(find.text('Cell 0,3'), findsNothing);

    // Scroll vertically so that row 1 is entirely behind pinned row 0.
    verticalController.jumpTo(100);
    await tester.pump();

    // Row 1 should still be built, maintaining the merge.
    expect(find.text('Cell 0,1'), findsOneWidget);
    expect(find.text('Cell 0,2'), findsNothing);
    expect(find.text('Cell 0,3'), findsNothing);
  });

  testWidgets(
    'Table does not crash when focusing outside of the table while focused text field is not in the view',
    (WidgetTester tester) async {
      // Regression test for https://github.com/flutter/flutter/issues/137112
      final verticalController = ScrollController();
      final horizontalController = ScrollController();
      addTearDown(() {
        verticalController.dispose();
        horizontalController.dispose();
      });

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                const TextField(key: Key('outside_textfield')),
                Expanded(
                  child: TableView.builder(
                    verticalDetails: ScrollableDetails.vertical(controller: verticalController),
                    horizontalDetails: ScrollableDetails.horizontal(
                      controller: horizontalController,
                    ),
                    cellBuilder: (BuildContext context, TableVicinity vicinity) {
                      return TableViewCell(
                        child: Center(
                          child: TextField(key: Key('cell_${vicinity.row}_${vicinity.column}')),
                        ),
                      );
                    },
                    columnCount: 20,
                    columnBuilder: (int index) {
                      return const TableSpan(
                        foregroundDecoration: TableSpanDecoration(
                          border: TableSpanBorder(trailing: BorderSide()),
                        ),
                        extent: FixedTableSpanExtent(100),
                      );
                    },
                    rowCount: 40,
                    rowBuilder: (int index) {
                      return TableSpan(
                        backgroundDecoration: TableSpanDecoration(
                          color: index.isEven ? Colors.purple[100] : null,
                          border: const TableSpanBorder(trailing: BorderSide(width: 3)),
                        ),
                        extent: const FixedTableSpanExtent(50),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      // 1. Select a TextField in the table.
      // Use the vicinity from the original crash report.
      const vicinity = TableVicinity(row: 5, column: 6);
      final Finder cellTextField = find.byKey(Key('cell_${vicinity.row}_${vicinity.column}'));
      // Bring it into view.
      verticalController.jumpTo(250);
      horizontalController.jumpTo(600);
      await tester.pumpAndSettle();

      await tester.tap(cellTextField);
      await tester.pumpAndSettle();
      expect(FocusManager.instance.primaryFocus, isNotNull);

      // 2. Scroll until it disappears from the view, without unfocusing it.
      verticalController.jumpTo(verticalController.offset + 1000);
      await tester.pumpAndSettle();

      // 3. Select another TextField outside of the table.
      final Finder outsideTextField = find.byKey(const Key('outside_textfield'));
      await tester.tap(outsideTextField);
      await tester.pumpAndSettle();

      // 4. Scroll back and ensure the table does not crash.
      verticalController.jumpTo(verticalController.offset - 1000);
      await tester.pumpAndSettle();
      expect(cellTextField, findsOneWidget);
    },
  );

  testWidgets('Trailing pinned columns and rows - smoke test', (WidgetTester tester) async {
    final horizontalController = ScrollController();
    final verticalController = ScrollController();
    addTearDown(() {
      verticalController.dispose();
      horizontalController.dispose();
    });

    Widget getTableView({
      int? columnCount = 10,
      int? rowCount = 10,
      int pinnedColumnCount = 0,
      int pinnedRowCount = 0,
      int trailingPinnedColumnCount = 0,
      int trailingPinnedRowCount = 0,
    }) {
      return TableView.builder(
        scrollCacheExtent: const ScrollCacheExtent.pixels(0.0),
        columnCount: columnCount,
        rowCount: rowCount,
        pinnedColumnCount: pinnedColumnCount,
        pinnedRowCount: pinnedRowCount,
        trailingPinnedColumnCount: trailingPinnedColumnCount,
        trailingPinnedRowCount: trailingPinnedRowCount,
        horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
        verticalDetails: ScrollableDetails.vertical(controller: verticalController),
        columnBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(100)),
        rowBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(100)),
        cellBuilder: (BuildContext context, TableVicinity vicinity) {
          return TableViewCell(child: Text('R${vicinity.row} C${vicinity.column}'));
        },
      );
    }

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 400,
            width: 400,
            child: getTableView(trailingPinnedColumnCount: 1, trailingPinnedRowCount: 1),
          ),
        ),
      ),
    );

    // Initial view: 0-2 rows/cols are visible (100 each), plus trailing pinned (Row 9, Column 9)
    expect(find.text('R0 C0'), findsOneWidget);
    expect(find.text('R9 C9'), findsOneWidget);
    expect(find.text('R0 C9'), findsOneWidget);
    expect(find.text('R9 C0'), findsOneWidget);

    expect(tester.getRect(find.text('R0 C9')).left, 300);
    expect(tester.getRect(find.text('R9 C0')).top, 300);

    // Scroll
    horizontalController.jumpTo(50);
    verticalController.jumpTo(50);
    await tester.pump();

    expect(tester.getRect(find.text('R0 C0')).left, -50);
    expect(tester.getRect(find.text('R0 C0')).top, -50);
    expect(tester.getRect(find.text('R0 C9')).left, 300);
    expect(tester.getRect(find.text('R9 C0')).top, 300);
    expect(tester.getRect(find.text('R9 C9')).left, 300);
    expect(tester.getRect(find.text('R9 C9')).top, 300);
  });

  // Regression test for https://github.com/flutter/flutter/issues/185842.
  testWidgets('Trailing pinned columns are excluded from the non-pinned column range', (
    WidgetTester tester,
  ) async {
    final horizontalController = ScrollController();
    addTearDown(horizontalController.dispose);
    final paintCounts = <int, int>{};

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 400,
            width: 400,
            child: TableView.builder(
              columnCount: 20,
              rowCount: 4,
              trailingPinnedColumnCount: 1,
              horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
              columnBuilder: (int index) => TableSpan(
                extent: const FixedTableSpanExtent(100),
                backgroundDecoration: CountingSpanDecoration(
                  index: index,
                  paintCounts: paintCounts,
                ),
              ),
              rowBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(100)),
              cellBuilder: (BuildContext context, TableVicinity vicinity) {
                return TableViewCell(child: Text('R${vicinity.row} C${vicinity.column}'));
              },
            ),
          ),
        ),
      ),
    );

    // Once scrolled to the end, no regular column reaches the trailing edge of
    // the layout target. That is where the range of non-pinned columns used to
    // fall back to the last column of the table, which is a trailing pinned
    // one, making it part of both the non-pinned and the trailing pinned
    // region.
    paintCounts.clear();
    horizontalController.jumpTo(horizontalController.position.maxScrollExtent);
    await tester.pump();

    expect(tester.takeException(), isNull);
    // The trailing pinned column is decorated once, by the trailing pinned
    // region only.
    expect(paintCounts[19], 1);
    expect(find.text('R0 C19'), findsOneWidget);
  });

  // Regression test for https://github.com/flutter/flutter/issues/185842.
  testWidgets('Trailing pinned rows are excluded from the non-pinned row range', (
    WidgetTester tester,
  ) async {
    final verticalController = ScrollController();
    addTearDown(verticalController.dispose);
    final paintCounts = <int, int>{};

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 400,
            width: 400,
            child: TableView.builder(
              columnCount: 4,
              rowCount: 20,
              trailingPinnedRowCount: 1,
              verticalDetails: ScrollableDetails.vertical(controller: verticalController),
              columnBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(100)),
              rowBuilder: (int index) => TableSpan(
                extent: const FixedTableSpanExtent(100),
                backgroundDecoration: CountingSpanDecoration(
                  index: index,
                  paintCounts: paintCounts,
                ),
              ),
              cellBuilder: (BuildContext context, TableVicinity vicinity) {
                return TableViewCell(child: Text('R${vicinity.row} C${vicinity.column}'));
              },
            ),
          ),
        ),
      ),
    );

    paintCounts.clear();
    verticalController.jumpTo(verticalController.position.maxScrollExtent);
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(paintCounts[19], 1);
    expect(find.text('R19 C0'), findsOneWidget);
  });

  // Regression test for https://github.com/flutter/flutter/issues/185842.
  testWidgets('Trailing pinned rows and columns are excluded from the non-pinned ranges together', (
    WidgetTester tester,
  ) async {
    final verticalController = ScrollController();
    addTearDown(verticalController.dispose);
    final horizontalController = ScrollController();
    addTearDown(horizontalController.dispose);
    final rowPaintCounts = <int, int>{};
    final columnPaintCounts = <int, int>{};

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 400,
            width: 400,
            child: TableView.builder(
              columnCount: 20,
              rowCount: 20,
              trailingPinnedColumnCount: 1,
              trailingPinnedRowCount: 1,
              verticalDetails: ScrollableDetails.vertical(controller: verticalController),
              horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
              columnBuilder: (int index) => TableSpan(
                extent: const FixedTableSpanExtent(100),
                backgroundDecoration: CountingSpanDecoration(
                  index: index,
                  paintCounts: columnPaintCounts,
                ),
              ),
              rowBuilder: (int index) => TableSpan(
                extent: const FixedTableSpanExtent(100),
                backgroundDecoration: CountingSpanDecoration(
                  index: index,
                  paintCounts: rowPaintCounts,
                ),
              ),
              cellBuilder: (BuildContext context, TableVicinity vicinity) {
                return TableViewCell(child: Text('R${vicinity.row} C${vicinity.column}'));
              },
            ),
          ),
        ),
      ),
    );

    rowPaintCounts.clear();
    columnPaintCounts.clear();
    verticalController.jumpTo(verticalController.position.maxScrollExtent);
    horizontalController.jumpTo(horizontalController.position.maxScrollExtent);
    await tester.pump();

    expect(tester.takeException(), isNull);
    // Each trailing pinned span is decorated once for each region it shares
    // with the other axis: the regular region and the trailing pinned one.
    expect(rowPaintCounts[19], 2);
    expect(columnPaintCounts[19], 2);
    // The corner cell belongs to the trailing pinned row and column only.
    expect(find.text('R19 C19'), findsOneWidget);
    expect(find.text('R19 C18'), findsOneWidget);
    expect(find.text('R18 C19'), findsOneWidget);
  });

  testWidgets('Regular columns are found when more than one column is trailing pinned', (
    WidgetTester tester,
  ) async {
    final verticalController = ScrollController();
    addTearDown(verticalController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 400,
            width: 400,
            child: TableView.builder(
              columnCount: 3,
              rowCount: 20,
              trailingPinnedColumnCount: 2,
              verticalDetails: ScrollableDetails.vertical(controller: verticalController),
              columnBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(100)),
              rowBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(100)),
              cellBuilder: (BuildContext context, TableVicinity vicinity) {
                return TableViewCell(child: Text('R${vicinity.row} C${vicinity.column}'));
              },
            ),
          ),
        ),
      ),
    );
    expect(find.text('R0 C0'), findsOneWidget);

    // Scrolling lays the table out again from the cached metrics, which binary
    // searches them for the first and last regular column. The trailing pinned
    // columns at the end of the metrics must not steer that search away from
    // the only regular column.
    verticalController.jumpTo(100);
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('R1 C0'), findsOneWidget);
    expect(find.text('R1 C1'), findsOneWidget);
    expect(find.text('R1 C2'), findsOneWidget);
  });

  testWidgets('Regular rows are found when more than one row is trailing pinned', (
    WidgetTester tester,
  ) async {
    final horizontalController = ScrollController();
    addTearDown(horizontalController.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 400,
            width: 400,
            child: TableView.builder(
              columnCount: 20,
              rowCount: 3,
              trailingPinnedRowCount: 2,
              horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
              columnBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(100)),
              rowBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(100)),
              cellBuilder: (BuildContext context, TableVicinity vicinity) {
                return TableViewCell(child: Text('R${vicinity.row} C${vicinity.column}'));
              },
            ),
          ),
        ),
      ),
    );
    expect(find.text('R0 C0'), findsOneWidget);

    horizontalController.jumpTo(100);
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('R0 C1'), findsOneWidget);
    expect(find.text('R1 C1'), findsOneWidget);
    expect(find.text('R2 C1'), findsOneWidget);
  });

  testWidgets('Intersections of leading and trailing pinned', (WidgetTester tester) async {
    const span = TableSpan(extent: FixedTableSpanExtent(100));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 400,
            width: 400,
            child: TableView.builder(
              columnCount: 10,
              rowCount: 10,
              pinnedColumnCount: 1,
              pinnedRowCount: 1,
              trailingPinnedColumnCount: 1,
              trailingPinnedRowCount: 1,
              columnBuilder: (int index) => span,
              rowBuilder: (int index) => span,
              cellBuilder: (BuildContext context, TableVicinity vicinity) {
                return TableViewCell(child: Text('R${vicinity.row} C${vicinity.column}'));
              },
            ),
          ),
        ),
      ),
    );

    // Leading-Leading intersection
    expect(tester.getRect(find.text('R0 C0')).topLeft, Offset.zero);
    // Leading-Trailing intersection (Row 0, Col 9)
    expect(tester.getRect(find.text('R0 C9')).topLeft, const Offset(300, 0));
    // Trailing-Leading intersection (Row 9, Col 0)
    expect(tester.getRect(find.text('R9 C0')).topLeft, const Offset(0, 300));
    // Trailing-Trailing intersection (Row 9, Col 9)
    expect(tester.getRect(find.text('R9 C9')).topLeft, const Offset(300, 300));

    // Non-pinned middle
    expect(tester.getRect(find.text('R1 C1')).topLeft, const Offset(100, 100));
  });

  testWidgets('Trailing pinned - merged cells validation', (WidgetTester tester) async {
    // Merged cell in trailing pinned row
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            height: 400,
            width: 400,
            child: TableView.builder(
              scrollCacheExtent: const ScrollCacheExtent.pixels(0.0),
              columnCount: 10,
              rowCount: 10,
              trailingPinnedRowCount: 2,
              columnBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(100)),
              rowBuilder: (int index) => const TableSpan(extent: FixedTableSpanExtent(100)),
              cellBuilder: (BuildContext context, TableVicinity vicinity) {
                if (vicinity.row >= 8 && vicinity.column == 0) {
                  return const TableViewCell(
                    rowMergeStart: 8,
                    rowMergeSpan: 2,
                    child: Text('Merged R8-9 C0'),
                  );
                }
                return TableViewCell(child: Text('R${vicinity.row} C${vicinity.column}'));
              },
            ),
          ),
        ),
      ),
    );

    // Merged cell should be at [0, 100] horizontally, and [200, 400] vertically
    // because Row 8 & 9 are trailing pinned (bottom 200 pixels).
    expect(find.text('Merged R8-9 C0'), findsOneWidget);
    final Rect mergedRect = tester.getRect(find.text('Merged R8-9 C0'));
    expect(mergedRect.top, 200);
    expect(mergedRect.bottom, 400);
  });

  group('Table pinned cells hit test', () {
    // Regression tests for https://github.com/flutter/flutter/issues/186876
    // Trailing pinned cells must take precedence over underlying scrollable cells
    // that have scrolled into the same screen rect.
    //
    // Geometry shared by all four tests (10 columns × 10 rows, 100 × 100 px,
    // viewport 400 × 400 px):
    //
    //   paintOffset.dx(col k) = k × 100 − scroll   (for non-pinned columns)
    //
    // At scroll = 525:
    //   • _targetTrailingColumnPixel = 825, so col 8 (trailingOffset = 900) is
    //     the last non-pinned column built (900 ≥ 825).
    //   • col 8 lands at x = 8×100 − 525 = 275 → paint rect x = 275..375.
    //   • Trailing pinned col 9 always sits at x = 300..400.
    //   • Both rects contain x = 350, so without the _sectionClipRectFor fix
    //     the forward child-list scan hits col 8 first and swallows the tap.
    //
    // At scroll = 500 the bug is NOT triggered: _targetTrailingColumnPixel = 800
    // causes col 7 (trailingOffset = 800) to be the last non-pinned column built
    // (col 8 is never added to the child list), so there is no overlap.
    // The same argument applies symmetrically for rows.

    testWidgets('Trailing pinned column takes precedence over scrolled-under regular cell', (
      WidgetTester tester,
    ) async {
      final horizontalController = ScrollController();
      addTearDown(horizontalController.dispose);
      TableVicinity? lastTapped;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 400,
              width: 400,
              child: TableView.builder(
                scrollCacheExtent: const ScrollCacheExtent.pixels(0.0),
                columnCount: 10,
                rowCount: 1,
                trailingPinnedColumnCount: 1,
                horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
                columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                rowBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                cellBuilder: (_, TableVicinity vicinity) {
                  return TableViewCell(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => lastTapped = vicinity,
                      child: const SizedBox.expand(),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );

      // col 8 (regular) lands at x = 275..375, overlapping the trailing
      // pinned col 9 (x = 300..400). A tap at x = 350 hits both; col 9 wins.
      horizontalController.jumpTo(525);
      await tester.pump();

      await tester.tapAt(const Offset(350, 50));
      await tester.pumpAndSettle();

      expect(
        lastTapped?.column,
        9,
        reason:
            'Trailing pinned column 9 must receive the tap; column 8 (scrolled underneath) must not.',
      );
    });

    testWidgets('Trailing pinned row takes precedence over scrolled-under regular cell', (
      WidgetTester tester,
    ) async {
      final verticalController = ScrollController();
      addTearDown(verticalController.dispose);
      TableVicinity? lastTapped;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 400,
              width: 400,
              child: TableView.builder(
                scrollCacheExtent: const ScrollCacheExtent.pixels(0.0),
                columnCount: 1,
                rowCount: 10,
                trailingPinnedRowCount: 1,
                verticalDetails: ScrollableDetails.vertical(controller: verticalController),
                columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                rowBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                cellBuilder: (_, TableVicinity vicinity) {
                  return TableViewCell(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => lastTapped = vicinity,
                      child: const SizedBox.expand(),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );

      // row 8 (regular) lands at y = 275..375, overlapping the trailing
      // pinned row 9 (y = 300..400). A tap at y = 350 hits both; row 9 wins.
      verticalController.jumpTo(525);
      await tester.pump();

      await tester.tapAt(const Offset(50, 350));
      await tester.pumpAndSettle();

      expect(
        lastTapped?.row,
        9,
        reason: 'Trailing pinned row 9 must receive the tap; row 8 (scrolled underneath) must not.',
      );
    });

    testWidgets('Trailing pinned corner cell takes precedence over scrolled-under regular cells', (
      WidgetTester tester,
    ) async {
      final horizontalController = ScrollController();
      addTearDown(horizontalController.dispose);
      final verticalController = ScrollController();
      addTearDown(verticalController.dispose);
      TableVicinity? lastTapped;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 400,
              width: 400,
              child: TableView.builder(
                scrollCacheExtent: const ScrollCacheExtent.pixels(0.0),
                columnCount: 10,
                rowCount: 10,
                trailingPinnedColumnCount: 1,
                trailingPinnedRowCount: 1,
                horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
                verticalDetails: ScrollableDetails.vertical(controller: verticalController),
                columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                rowBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                cellBuilder: (_, TableVicinity vicinity) {
                  return TableViewCell(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => lastTapped = vicinity,
                      child: const SizedBox.expand(),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );

      // Regular cell (row 8, col 8) lands at x = 275..375, y = 275..375,
      // overlapping the trailing corner cell (row 9, col 9) at x = 300..400,
      // y = 300..400. A tap at (350, 350) hits both; (row 9, col 9) wins.
      horizontalController.jumpTo(525);
      verticalController.jumpTo(525);
      await tester.pump();

      await tester.tapAt(const Offset(350, 350));
      await tester.pumpAndSettle();

      expect(
        lastTapped,
        const TableVicinity(column: 9, row: 9),
        reason:
            'Trailing pinned corner cell (row 9, col 9) must receive the tap; the regular cell (row 8, col 8) scrolled underneath must not.',
      );
    });

    testWidgets('Leading and trailing pinned columns each clip to their own viewport band', (
      WidgetTester tester,
    ) async {
      final horizontalController = ScrollController();
      addTearDown(horizontalController.dispose);
      final tappedColumns = <int>[];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 100,
              width: 400,
              child: TableView.builder(
                scrollCacheExtent: const ScrollCacheExtent.pixels(0.0),
                columnCount: 10,
                rowCount: 1,
                // col 0  → always at x = 0..100
                pinnedColumnCount: 1,
                // col 9  → always at x = 300..400
                trailingPinnedColumnCount: 1,
                horizontalDetails: ScrollableDetails.horizontal(controller: horizontalController),
                columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                rowBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                cellBuilder: (_, TableVicinity vicinity) {
                  return TableViewCell(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => tappedColumns.add(vicinity.column),
                      child: const SizedBox.expand(),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );

      // With leading pinned extent = 100 and trailing pinned extent = 100 the
      // non-pinned band is x = 100..300 (200 px wide).  The formula becomes
      //   paintOffset.dx(col k) = k×100 − scroll
      // so col 8 lands at x = 275..375 at scroll = 525, overlapping trailing
      // col 9 (x = 300..400) at x = 300..375.
      horizontalController.jumpTo(525);
      await tester.pump();

      // 1. Tap the trailing band (x = 350) → col 9, NOT the underlying col 8.
      await tester.tapAt(const Offset(350, 50));
      await tester.pumpAndSettle();
      expect(
        tappedColumns.last,
        9,
        reason: 'Tap at x=350 should hit trailing pinned col 9, not col 8.',
      );

      // 2. Tap the leading band (x = 50) → col 0.
      await tester.tapAt(const Offset(50, 50));
      await tester.pumpAndSettle();
      expect(tappedColumns.last, 0, reason: 'Tap at x=50 should hit leading pinned col 0.');

      // 3. Tap the middle of the non-pinned band (x = 200) → neither pinned col.
      await tester.tapAt(const Offset(200, 50));
      await tester.pumpAndSettle();
      expect(
        tappedColumns.last,
        isNot(anyOf(0, 9)),
        reason: 'Tap at x=200 should hit a non-pinned column.',
      );
    });

    testWidgets(
      'Tapping on a pinned column in an aligned table (with _hAlignmentOffset) registers correctly',
      (WidgetTester tester) async {
        TableVicinity? lastTapped;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 400,
                width: 400,
                child: TableView.builder(
                  scrollCacheExtent: const ScrollCacheExtent.pixels(0.0),
                  columnCount: 3,
                  rowCount: 1,
                  pinnedColumnCount: 1,
                  alignment: Alignment.center,
                  columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                  rowBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                  cellBuilder: (_, TableVicinity vicinity) {
                    return TableViewCell(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => lastTapped = vicinity,
                        child: const SizedBox.expand(),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        // Pinned column 0 is at x = 50..150 due to Alignment.center. Tap at (100, 200).
        await tester.tapAt(const Offset(100, 200));
        await tester.pumpAndSettle();

        expect(
          lastTapped,
          TableVicinity.zero,
          reason:
              'Tapping at x=100 (inside aligned pinned column 0) should register a tap on column 0.',
        );
      },
    );

    testWidgets(
      'Tapping on a pinned row in an aligned table (with _vAlignmentOffset) registers correctly',
      (WidgetTester tester) async {
        TableVicinity? lastTapped;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 600,
                width: 100,
                child: TableView.builder(
                  columnCount: 1,
                  rowCount: 3,
                  pinnedRowCount: 1,
                  alignment: Alignment.center,
                  columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                  rowBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                  cellBuilder: (_, TableVicinity vicinity) {
                    return TableViewCell(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => lastTapped = vicinity,
                        child: const SizedBox.expand(),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        // Row 0 (leading pinned) is at y = 150..250.
        await tester.tapAt(const Offset(50, 200));
        await tester.pumpAndSettle();
        expect(
          lastTapped?.row,
          0,
          reason:
              'Leading pinned row 0 shifted to y = 150..250 by the alignment offset must receive a tap at y = 200.',
        );

        // Row 1 (non-pinned) is at y = 250..350.
        await tester.tapAt(const Offset(50, 300));
        await tester.pumpAndSettle();
        expect(
          lastTapped?.row,
          1,
          reason: 'Non-pinned row 1 at y = 250..350 must receive a tap at y = 300.',
        );
      },
    );

    testWidgets(
      'Tapping on pinned cells in an aligned table with both _hAlignmentOffset and _vAlignmentOffset non-zero',
      (WidgetTester tester) async {
        TableVicinity? lastTapped;

        // 2 columns (col 0 leading pinned) x 2 rows (row 0 leading pinned),
        // each 100 px.  Viewport 600 x 600 px.  Table = 200 x 200 px.
        // Alignment.center:
        //   _hAlignmentOffset = (600 − 200) × 0.5 = 200
        //   _vAlignmentOffset = (600 − 200) × 0.5 = 200
        //
        // Cell positions (paintOffset):
        //   (col 0, row 0) — (L,L) corner     -> [200, 300) x [200, 300)
        //   (col 0, row 1) — (L,N)            -> [200, 300) x [300, 400)
        //   (col 1, row 0) — (N,L)            -> [300, 400) x [200, 300)
        //   (col 1, row 1) — (N,N)            -> [300, 400) x [300, 400)
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 600,
                width: 600,
                child: TableView.builder(
                  columnCount: 2,
                  rowCount: 2,
                  pinnedColumnCount: 1,
                  pinnedRowCount: 1,
                  alignment: Alignment.center,
                  columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                  rowBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                  cellBuilder: (_, TableVicinity vicinity) {
                    return TableViewCell(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => lastTapped = vicinity,
                        child: const SizedBox.expand(),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        // (L,L) corner — both column AND row clip must be shifted.
        await tester.tapAt(const Offset(250, 250));
        await tester.pumpAndSettle();
        expect(
          lastTapped,
          TableVicinity.zero,
          reason: '(L,L) corner cell at [200,300)x[200,300) must receive tap at (250,250).',
        );

        // (L,N) — only the column clip needs shifting.
        await tester.tapAt(const Offset(250, 350));
        await tester.pumpAndSettle();
        expect(
          lastTapped,
          const TableVicinity(column: 0, row: 1),
          reason: '(L,N) cell at [200,300)x[300,400) must receive tap at (250,350).',
        );

        // (N,L) — only the row clip needs shifting.
        await tester.tapAt(const Offset(350, 250));
        await tester.pumpAndSettle();
        expect(
          lastTapped,
          const TableVicinity(column: 1, row: 0),
          reason: '(N,L) cell at [300,400)x[200,300) must receive tap at (350,250).',
        );

        // (N,N) — neither clip needs shifting; verifies no regression.
        await tester.tapAt(const Offset(350, 350));
        await tester.pumpAndSettle();
        expect(
          lastTapped,
          const TableVicinity(column: 1, row: 1),
          reason: '(N,N) cell at [300,400)x[300,400) must receive tap at (350,350).',
        );
      },
    );

    testWidgets('Tapping on a pinned column in a reversed + aligned table registers correctly', (
      WidgetTester tester,
    ) async {
      TableVicinity? lastTapped;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 100,
              width: 600,
              child: TableView.builder(
                columnCount: 3,
                rowCount: 1,
                pinnedColumnCount: 1,
                alignment: Alignment.center,
                horizontalDetails: const ScrollableDetails.horizontal(reverse: true),
                columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                rowBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                cellBuilder: (_, TableVicinity vicinity) {
                  return TableViewCell(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => lastTapped = vicinity,
                      child: const SizedBox.expand(),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );

      // Leading pinned col 0 is at x = 350..450 (shifted left by alignment
      // in the reversed direction).
      await tester.tapAt(const Offset(400, 50));
      await tester.pumpAndSettle();
      expect(
        lastTapped?.column,
        0,
        reason:
            'Leading pinned col 0 is at x = 350..450 in a reversed + aligned table; a tap at x = 400 must reach it.',
      );
    });

    testWidgets('Trailing pinned row takes precedence when the vertical axis is reversed', (
      WidgetTester tester,
    ) async {
      final verticalController = ScrollController();
      addTearDown(verticalController.dispose);
      TableVicinity? lastTapped;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 400,
              width: 400,
              child: TableView.builder(
                scrollCacheExtent: const ScrollCacheExtent.pixels(0.0),
                columnCount: 1,
                rowCount: 10,
                trailingPinnedRowCount: 1,
                verticalDetails: ScrollableDetails.vertical(
                  controller: verticalController,
                  reverse: true,
                ),
                columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                rowBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                cellBuilder: (_, TableVicinity vicinity) {
                  return TableViewCell(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => lastTapped = vicinity,
                      child: const SizedBox.expand(),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );

      // Mirrored vertically: row 8 (regular) lands at y = 25..125, overlapping
      // the trailing pinned row 9 at y = 0..100.
      verticalController.jumpTo(525);
      await tester.pump();

      await tester.tapAt(const Offset(50, 50));
      await tester.pumpAndSettle();

      expect(
        lastTapped?.row,
        9,
        reason: 'Trailing pinned row 9 must receive the tap; row 8 (scrolled underneath) must not.',
      );
    });

    testWidgets('Trailing pinned corner cell takes precedence when both axes are reversed', (
      WidgetTester tester,
    ) async {
      final horizontalController = ScrollController();
      addTearDown(horizontalController.dispose);
      final verticalController = ScrollController();
      addTearDown(verticalController.dispose);
      TableVicinity? lastTapped;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              height: 400,
              width: 400,
              child: TableView.builder(
                scrollCacheExtent: const ScrollCacheExtent.pixels(0.0),
                columnCount: 10,
                rowCount: 10,
                trailingPinnedColumnCount: 1,
                trailingPinnedRowCount: 1,
                horizontalDetails: ScrollableDetails.horizontal(
                  controller: horizontalController,
                  reverse: true,
                ),
                verticalDetails: ScrollableDetails.vertical(
                  controller: verticalController,
                  reverse: true,
                ),
                columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                rowBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                cellBuilder: (_, TableVicinity vicinity) {
                  return TableViewCell(
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () => lastTapped = vicinity,
                      child: const SizedBox.expand(),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );

      // Mirrored on both axes: the regular cell (row 8, col 8) lands at
      // x = 25..125, y = 25..125, overlapping the trailing corner cell
      // (row 9, col 9) at x = 0..100, y = 0..100.
      horizontalController.jumpTo(525);
      verticalController.jumpTo(525);
      await tester.pump();

      await tester.tapAt(const Offset(50, 50));
      await tester.pumpAndSettle();

      expect(
        lastTapped,
        const TableVicinity(column: 9, row: 9),
        reason:
            'Trailing pinned corner cell (row 9, col 9) must receive the tap; the regular cell (row 8, col 8) scrolled underneath must not.',
      );
    });

    testWidgets(
      'Tapping on a pinned row in a vertically reversed + aligned table registers correctly',
      (WidgetTester tester) async {
        TableVicinity? lastTapped;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SizedBox(
                height: 600,
                width: 100,
                child: TableView.builder(
                  columnCount: 1,
                  rowCount: 3,
                  pinnedRowCount: 1,
                  alignment: Alignment.center,
                  verticalDetails: const ScrollableDetails.vertical(reverse: true),
                  columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                  rowBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                  cellBuilder: (_, TableVicinity vicinity) {
                    return TableViewCell(
                      child: GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => lastTapped = vicinity,
                        child: const SizedBox.expand(),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
        );

        // Leading pinned row 0 is at y = 350..450 (shifted up by alignment
        // in the reversed direction).
        await tester.tapAt(const Offset(50, 400));
        await tester.pumpAndSettle();
        expect(
          lastTapped?.row,
          0,
          reason:
              'Leading pinned row 0 is at y = 350..450 in a reversed + aligned table; a tap at y = 400 must reach it.',
        );
      },
    );

    testWidgets(
      'Tapping on a pinned column in an RTL table with directional alignment registers correctly',
      (WidgetTester tester) async {
        TableVicinity? lastTapped;

        await tester.pumpWidget(
          MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: Scaffold(
                body: SizedBox(
                  height: 100,
                  width: 600,
                  child: TableView.builder(
                    columnCount: 3,
                    rowCount: 1,
                    pinnedColumnCount: 1,
                    alignment: AlignmentDirectional.centerStart,
                    columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                    rowBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
                    cellBuilder: (_, TableVicinity vicinity) {
                      return TableViewCell(
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => lastTapped = vicinity,
                          child: const SizedBox.expand(),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        );

        // In RTL, centerStart resolves to centerRight, so the table is pushed to
        // the right edge and leading pinned col 0 is at x = 300..400.
        await tester.tapAt(const Offset(350, 50));
        await tester.pumpAndSettle();
        expect(
          lastTapped?.column,
          0,
          reason:
              'Leading pinned col 0 is at x = 300..400 in an RTL table aligned to centerStart; a tap at x = 350 must reach it.',
        );
      },
    );
  });

  testWidgets('RenderTableViewport resolves viewport-relative scrollCacheExtent into pixels', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: TableView.builder(
          columnCount: 20,
          rowCount: 20,
          columnBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
          rowBuilder: (_) => const TableSpan(extent: FixedTableSpanExtent(100)),
          cellBuilder: (_, TableVicinity vicinity) {
            return TableViewCell(child: Text('R${vicinity.row}:C${vicinity.column}'));
          },
        ),
      ),
    );

    final RenderTableViewport viewport = tester.renderObject<RenderTableViewport>(
      find.byType(TableViewport),
    );
    // Viewport is 800x600. A 0.5 viewport cache extent resolves to 400px
    // horizontally (cols 0..11, 1200px total) and 300px vertically (rows
    // 0..8, 900px total).
    viewport.scrollCacheExtent = const ScrollCacheExtent.viewport(0.5);
    await tester.pump();

    expect(find.text('R0:C11'), findsOneWidget);
    expect(find.text('R0:C12'), findsNothing);
    expect(find.text('R8:C0'), findsOneWidget);
    expect(find.text('R9:C0'), findsNothing);
  });
}

class _NullBuildContext implements BuildContext, TwoDimensionalChildManager {
  @override
  Object? noSuchMethod(Invocation invocation) => throw UnimplementedError();
}

RenderTableViewport getViewport(WidgetTester tester, Key childKey) {
  return RenderAbstractViewport.of(tester.renderObject(find.byKey(childKey)))
      as RenderTableViewport;
}

class TestTableSpanExtent extends TableSpanExtent {
  late TableSpanExtentDelegate delegate;

  @override
  double calculateExtent(TableSpanExtentDelegate delegate) {
    this.delegate = delegate;
    return 100;
  }
}
