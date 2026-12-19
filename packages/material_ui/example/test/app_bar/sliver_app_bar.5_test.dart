// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/gestures.dart';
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

  testWidgets(
    'FlexibleSpaceBar title is centered on iOS and macOS',
    (WidgetTester tester) async {
      await tester.pumpWidget(const example.SliverAppBarTabBarApp());

      // FlexibleSpaceBar.centerTitle defaults to true on iOS and macOS.
      final Finder title = find.text('Travel');
      final double centerX = tester.getCenter(find.byType(Scaffold)).dx;
      expect(tester.getCenter(title).dx, centerX);

      // Collapse the app bar.
      await tester.drag(find.text('Flights item 0'), const Offset(0.0, -300.0));
      await tester.pumpAndSettle();

      expect(tester.getCenter(title).dx, centerX);
    },
    variant: const TargetPlatformVariant(<TargetPlatform>{
      TargetPlatform.iOS,
      TargetPlatform.macOS,
    }),
  );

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

  testWidgets(
    'Does not throw when switching tabs after scrolling a tab on desktop',
    (WidgetTester tester) async {
      // Regression test for https://github.com/flutter/flutter/issues/183199.
      //
      // Without the ScrollConfiguration in the example, the default desktop
      // scrollbars attach to the NestedScrollView's shared inner
      // ScrollController, and throw when more than one ScrollPosition is
      // attached to it, which happens during a tab transition.
      await tester.pumpWidget(const example.SliverAppBarTabBarApp());
      await tester.pumpAndSettle();

      // The example disables the default scrollbars for the tab views.
      expect(find.byType(Scrollbar), findsNothing);

      // Collapse the app bar and scroll the first tab's list.
      await tester.drag(find.text('Flights item 0'), const Offset(0.0, -300.0));
      await tester.pump();

      // Start, but don't finish, a tab transition, so that the scroll views of
      // both tabs are attached to the shared inner ScrollController.
      await tester.fling(
        find.byType(TabBarView),
        const Offset(-300.0, 0.0),
        800.0,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 30));

      // Scroll with a mouse wheel in the middle of the transition.
      final pointer = TestPointer(1, PointerDeviceKind.mouse);
      final Offset center = tester.getCenter(find.byType(TabBarView));
      await tester.sendEventToBinding(pointer.hover(center));
      await tester.sendEventToBinding(pointer.scroll(const Offset(0.0, 60.0)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Hotels item 0'), findsOneWidget);
    },
    variant: TargetPlatformVariant.desktop(),
  );
}
