// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

// Regression tests for https://github.com/flutter/flutter/issues/158238
void main() {
  late StatefulNavigationShell shell;

  Future<GoRouter> createRouter(WidgetTester tester) async {
    final router = GoRouter(
      initialLocation: '/a',
      routes: <RouteBase>[
        StatefulShellRoute.indexedStack(
          builder: (_, _, StatefulNavigationShell navigationShell) {
            shell = navigationShell;
            return navigationShell;
          },
          branches: <StatefulShellBranch>[
            StatefulShellBranch(
              routes: <RouteBase>[GoRoute(path: '/a', builder: (_, _) => const Text('A'))],
            ),
            StatefulShellBranch(
              routes: <RouteBase>[
                GoRoute(
                  path: '/b',
                  builder: (_, _) => const Text('B'),
                  routes: <RouteBase>[
                    GoRoute(path: 'detail', builder: (_, _) => const Text('Detail')),
                  ],
                ),
              ],
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    return router;
  }

  testWidgets('a page popped right before going to another branch stays popped', (
    WidgetTester tester,
  ) async {
    final GoRouter router = await createRouter(tester);
    router.go('/b/detail');
    await tester.pumpAndSettle();
    expect(find.text('Detail'), findsOneWidget);

    // In the same frame, so the shell is never built with /b.
    router.pop();
    router.go('/a');
    await tester.pumpAndSettle();
    expect(find.text('A'), findsOneWidget);

    shell.goBranch(1);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/b');
    expect(find.text('B'), findsOneWidget);
    expect(find.text('Detail'), findsNothing);

    router.go('/b/detail');
    await tester.pumpAndSettle();
    expect(find.text('Detail'), findsOneWidget);
  });

  testWidgets('a pushed page popped right before going to another branch stays popped', (
    WidgetTester tester,
  ) async {
    final GoRouter router = await createRouter(tester);
    router.go('/b');
    await tester.pumpAndSettle();
    unawaited(router.push<void>('/b/detail'));
    await tester.pumpAndSettle();
    expect(find.text('Detail'), findsOneWidget);

    router.pop();
    shell.goBranch(0);
    await tester.pumpAndSettle();
    expect(find.text('A'), findsOneWidget);

    shell.goBranch(1);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, '/b');
    expect(find.text('B'), findsOneWidget);
    expect(find.text('Detail'), findsNothing);

    unawaited(router.push<void>('/b/detail'));
    await tester.pumpAndSettle();
    expect(find.text('Detail'), findsOneWidget);
  });
}
