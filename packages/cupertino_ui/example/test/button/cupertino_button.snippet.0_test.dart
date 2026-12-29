// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:cupertino_ui_examples/button/cupertino_button.snippet.0.dart'
    as example;
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Buttons with zero padding fit in the navigation bar', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const CupertinoApp(home: example.CupertinoButtonPaddingExample()),
    );

    final Rect toolbar = tester.getRect(find.byType(NavigationToolbar));

    // The leading text is not clipped and is vertically centered.
    final Finder text = find.text('Cancel');
    expect(tester.renderObject(text), isNot(paints..clipRect()));
    expect(
      tester.getCenter(text).dy,
      moreOrLessEquals(toolbar.center.dy, epsilon: 0.5),
    );

    // The trailing icon is laid out at its full size and is vertically
    // centered.
    final Rect icon = tester.getRect(find.byIcon(CupertinoIcons.add));
    expect(icon.height, moreOrLessEquals(icon.width));
    expect(icon.center.dy, moreOrLessEquals(toolbar.center.dy, epsilon: 0.5));
  });
}
