// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:cupertino_ui_examples/nav_bar/cupertino_navigation_bar.snippet.0.dart'
    as example;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Leading button with zero padding fits in the navigation bar', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const CupertinoApp(home: example.NavBarLeadingButtonExample()),
    );

    final Rect toolbar = tester.getRect(find.byType(NavigationToolbar));

    // The button's text is not clipped and is vertically centered.
    final Finder text = find.text('Cancel');
    expect(tester.renderObject(text), isNot(paints..clipRect()));
    expect(
      tester.getCenter(text).dy,
      moreOrLessEquals(toolbar.center.dy, epsilon: 0.5),
    );
  });
}
