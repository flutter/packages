// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:cupertino_ui_examples/nav_bar/cupertino_navigation_bar.snippet.1.dart'
    as example;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Trailing button with zero padding fits in the navigation bar', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const CupertinoApp(home: example.NavBarTrailingButtonExample()),
    );

    final Rect toolbar = tester.getRect(find.byType(NavigationToolbar));

    // The button's icon is laid out at its full size and is vertically
    // centered.
    final Rect icon = tester.getRect(find.byIcon(CupertinoIcons.add));
    expect(icon.height, moreOrLessEquals(icon.width));
    expect(icon.center.dy, moreOrLessEquals(toolbar.center.dy, epsilon: 0.5));
  });
}
