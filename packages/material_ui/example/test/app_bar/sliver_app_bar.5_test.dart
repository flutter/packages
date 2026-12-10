// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:material_ui_examples/app_bar/sliver_app_bar.5.dart' as example;

void main() {
  testWidgets('FlexibleSpaceBar title does not overlap the TabBar', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const example.SliverAppBarTabBarApp());

    final Finder title = find.text('Travel');
    final Finder tabBar = find.byType(TabBar);

    // Expanded.
    expect(tester.getBottomLeft(tabBar).dy, 200.0);
    expect(tester.getRect(title).overlaps(tester.getRect(tabBar)), isFalse);
    expect(
      tester.getBottomLeft(title).dy,
      lessThanOrEqualTo(tester.getTopLeft(tabBar).dy),
    );

    // Collapse the app bar.
    await tester.drag(find.text('Flights item 0'), const Offset(0.0, -300.0));
    await tester.pumpAndSettle();

    // The app bar is pinned, so the toolbar and the tab bar remain visible,
    // and the title moves into the toolbar above the tabs.
    expect(tester.getTopLeft(tabBar).dy, kToolbarHeight);
    expect(tester.getRect(title).overlaps(tester.getRect(tabBar)), isFalse);
    expect(tester.getTopLeft(title).dy, greaterThanOrEqualTo(0.0));
    expect(
      tester.getBottomLeft(title).dy,
      lessThanOrEqualTo(tester.getTopLeft(tabBar).dy),
    );
  });

  testWidgets('Tab content is not hidden behind the pinned app bar', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const example.SliverAppBarTabBarApp());

    // Scroll the outer scroll view until the app bar is fully collapsed,
    // without scrolling the tab's own scroll view.
    final NestedScrollViewState nestedScrollView = tester.state(
      find.byType(NestedScrollView),
    );
    final ScrollController outerController = nestedScrollView.outerController;
    outerController.jumpTo(outerController.position.maxScrollExtent);
    await tester.pumpAndSettle();

    final double tabBarBottom = tester.getBottomLeft(find.byType(TabBar)).dy;
    expect(tabBarBottom, kToolbarHeight + kTextTabBarHeight);
    // The first item starts right below the tab bar instead of underneath it.
    expect(
      tester.getTopLeft(find.widgetWithText(ListTile, 'Flights item 0')).dy,
      tabBarBottom,
    );
  });

  testWidgets('Tapping a tab shows its content', (WidgetTester tester) async {
    await tester.pumpWidget(const example.SliverAppBarTabBarApp());

    expect(find.text('Flights item 0'), findsOneWidget);
    expect(find.text('Hotels item 0'), findsNothing);

    await tester.tap(find.text('Hotels'));
    await tester.pumpAndSettle();

    expect(find.text('Flights item 0'), findsNothing);
    expect(find.text('Hotels item 0'), findsOneWidget);

    await tester.tap(find.text('Cars'));
    await tester.pumpAndSettle();

    expect(find.text('Hotels item 0'), findsNothing);
    expect(find.text('Cars item 0'), findsOneWidget);
  });
}
