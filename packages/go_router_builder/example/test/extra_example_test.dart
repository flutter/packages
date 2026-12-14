// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:go_router_builder_example/extra_example.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> pumpRouter(WidgetTester tester) async {
    final router = GoRouter(routes: $appRoutes, initialLocation: '/splash');
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  }

  testWidgets('Optional extra is passed to the route', (
    WidgetTester tester,
  ) async {
    await pumpRouter(tester);

    await tester.tap(find.widgetWithText(ElevatedButton, 'Optional Extra'));
    await tester.pumpAndSettle();

    expect(find.byType(OptionalExtraScreen), findsOne);
    expect(find.text('Extra: 2'), findsOne);
  });

  testWidgets(
    'Going to a sub-route with an extra of another type does not throw',
    (WidgetTester tester) async {
      await pumpRouter(tester);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Optional Extra'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Go to child'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Child extra: go'), findsOne);
      // The parent route is rebuilt from the location and cannot get its own
      // extra back, so it falls back to null.
      expect(find.text('Extra: null', skipOffstage: false), findsOne);
    },
  );

  testWidgets(
    'Pushing a sub-route with an extra of another type does not throw',
    (WidgetTester tester) async {
      await pumpRouter(tester);

      await tester.tap(find.widgetWithText(ElevatedButton, 'Optional Extra'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(ElevatedButton, 'Push child'));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.text('Child extra: push'), findsOne);
      // The parent page below keeps the extra it was opened with.
      expect(find.text('Extra: 2', skipOffstage: false), findsOne);
    },
  );
}
