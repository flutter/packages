// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:go_router_examples/go_relative.dart' as example;

void main() {
  testWidgets('a second tap before the next frame does not append the same path twice', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const example.MyApp());
    final Finder details = find.text('Go to the Details screen');
    await tester.tap(details);
    await tester.tap(details);
    await tester.pumpAndSettle();
    expect(find.byType(example.DetailsScreen), findsOneWidget);

    final Finder settings = find.text('Go to the Settings screen');
    await tester.tap(settings);
    await tester.tap(settings);
    await tester.pumpAndSettle();
    expect(find.byType(example.SettingsScreen), findsOneWidget);

    await tester.tap(find.text('Go back'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Go back'));
    await tester.pumpAndSettle();
    expect(find.byType(example.HomeScreen), findsOneWidget);
  });

  testWidgets('an absolute navigation takes effect before a pending relative tap', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const example.MyApp());
    final Finder details = find.text('Go to the Details screen');
    tester.element(details).go('/details/settings');
    await tester.tap(details);
    await tester.pumpAndSettle();
    expect(find.byType(example.SettingsScreen), findsOneWidget);

    tester.element(find.byType(example.SettingsScreen)).go('/');
    await tester.pumpAndSettle();
  });

  testWidgets('example works', (WidgetTester tester) async {
    await tester.pumpWidget(const example.MyApp());
    expect(find.byType(example.HomeScreen), findsOneWidget);

    await tester.tap(find.text('Go to the Details screen'));
    await tester.pumpAndSettle();
    expect(find.byType(example.DetailsScreen), findsOneWidget);

    await tester.tap(find.text('Go to the Settings screen'));
    await tester.pumpAndSettle();
    expect(find.byType(example.SettingsScreen), findsOneWidget);

    await tester.tap(find.text('Go back'));
    await tester.pumpAndSettle();
    expect(find.byType(example.DetailsScreen), findsOneWidget);

    await tester.tap(find.text('Go back'));
    await tester.pumpAndSettle();
    expect(find.byType(example.HomeScreen), findsOneWidget);
  });
}
