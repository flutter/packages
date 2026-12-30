// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:go_router/src/misc/error_screen.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

Future<GoRouter> createGoRouter(
  WidgetTester tester, {
  Listenable? refreshListenable,
  bool dispose = true,
}) async {
  final router = GoRouter(
    initialLocation: '/',
    routes: <GoRoute>[
      GoRoute(path: '/', builder: (_, _) => const DummyStatefulWidget()),
      GoRoute(path: '/a', builder: (_, _) => const DummyStatefulWidget()),
      GoRoute(path: '/error', builder: (_, _) => const ErrorScreen(null)),
    ],
    refreshListenable: refreshListenable,
  );
  if (dispose) {
    addTearDown(router.dispose);
  }
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  return router;
}

Future<GoRouter> createGoRouterWithStatefulShellRoute(WidgetTester tester) async {
  final router = GoRouter(
    initialLocation: '/',
    routes: <RouteBase>[
      GoRoute(path: '/', builder: (_, _) => const DummyStatefulWidget()),
      GoRoute(path: '/a', builder: (_, _) => const DummyStatefulWidget()),
      StatefulShellRoute.indexedStack(
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/c',
                builder: (_, _) => const DummyStatefulWidget(),
                routes: <RouteBase>[
                  GoRoute(path: 'c1', builder: (_, _) => const DummyStatefulWidget()),
                  GoRoute(path: 'c2', builder: (_, _) => const DummyStatefulWidget()),
                ],
              ),
            ],
          ),
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/d',
                builder: (_, _) => const DummyStatefulWidget(),
                routes: <RouteBase>[
                  GoRoute(path: 'd1', builder: (_, _) => const DummyStatefulWidget()),
                ],
              ),
            ],
          ),
        ],
        builder: mockStackedShellBuilder,
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  return router;
}

Future<GoRouter> createGoRouterWithStatefulShellRouteAndPopScopes(
  WidgetTester tester, {
  bool canPopShellRouteBuilder = true,
  bool canPopBranch = true,
  bool canPopBranchSubRoute = true,
  PopInvokedWithResultCallback<bool>? onPopShellRouteBuilder,
  PopInvokedWithResultCallback<bool>? onPopBranch,
  PopInvokedWithResultCallback<bool>? onPopBranchSubRoute,
}) async {
  final router = GoRouter(
    initialLocation: '/c',
    routes: <RouteBase>[
      StatefulShellRoute.indexedStack(
        branches: <StatefulShellBranch>[
          StatefulShellBranch(
            routes: <RouteBase>[
              GoRoute(
                path: '/c',
                builder: (_, _) => PopScope(
                  onPopInvokedWithResult: onPopBranch,
                  canPop: canPopBranch,
                  child: const Text('Home'),
                ),
                routes: <RouteBase>[
                  GoRoute(
                    path: 'c1',
                    builder: (_, _) => PopScope(
                      onPopInvokedWithResult: onPopBranchSubRoute,
                      canPop: canPopBranchSubRoute,
                      child: const Text('SubRoute'),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
        builder:
            (BuildContext context, GoRouterState state, StatefulNavigationShell navigationShell) =>
                PopScope(
                  onPopInvokedWithResult: onPopShellRouteBuilder,
                  canPop: canPopShellRouteBuilder,
                  child: navigationShell,
                ),
      ),
    ],
  );

  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  return router;
}

void main() {
  group('pop', () {
    testWidgets('restore() update currentConfiguration in pop()', (WidgetTester tester) async {
      final valueNotifier = ValueNotifier<int>(0);
      final GoRouter goRouter = await createGoRouter(
        tester,
        refreshListenable: valueNotifier,
        dispose: false,
      );

      goRouter.push('/a');
      await tester.pumpAndSettle();

      goRouter.pop();
      valueNotifier.notifyListeners();
      await tester.pumpAndSettle();
      expect(goRouter.routerDelegate.currentConfiguration.matches.last.matchedLocation, '/');

      addTearDown(valueNotifier.dispose);
      addTearDown(goRouter.dispose);
    });

    testWidgets('removes the last element', (WidgetTester tester) async {
      final GoRouter goRouter = await createGoRouter(tester)
        ..push('/error');
      await tester.pumpAndSettle();
      expect(find.byType(ErrorScreen), findsOneWidget);
      final RouteMatchBase last = goRouter.routerDelegate.currentConfiguration.matches.last;
      await goRouter.routerDelegate.popRoute();
      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 1);
      expect(goRouter.routerDelegate.currentConfiguration.matches.contains(last), false);
    });

    testWidgets('PopScope intercepts back button on root route', (WidgetTester tester) async {
      var didPop = false;

      final goRouter = GoRouter(
        initialLocation: '/',
        routes: <GoRoute>[
          GoRoute(
            path: '/',
            builder: (_, _) => PopScope(
              onPopInvokedWithResult: (bool result, _) {
                didPop = true;
              },
              canPop: false,
              child: const Text('Home'),
            ),
          ),
        ],
      );

      addTearDown(goRouter.dispose);

      await tester.pumpWidget(MaterialApp.router(routerConfig: goRouter));

      expect(find.text('Home'), findsOneWidget);

      // Simulate back button press
      await tester.binding.handlePopRoute();

      await tester.pumpAndSettle();

      // Verify that PopScope intercepted the back button
      expect(didPop, isTrue);
      expect(find.text('Home'), findsOneWidget);
    });

    testWidgets('PopScope intercepts back button on StatefulShellRoute builder route', (
      WidgetTester tester,
    ) async {
      var didPopShellRouteBuilder = false;
      var didPopBranch = false;
      var didPopBranchSubRoute = false;

      await createGoRouterWithStatefulShellRouteAndPopScopes(
        tester,
        canPopShellRouteBuilder: false,
        onPopShellRouteBuilder: (_, _) => didPopShellRouteBuilder = true,
        onPopBranch: (_, _) => didPopBranch = true,
        onPopBranchSubRoute: (_, _) => didPopBranchSubRoute = true,
      );

      expect(find.text('Home'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      // Verify that PopScope intercepted the back button
      expect(didPopShellRouteBuilder, isTrue);
      expect(didPopBranch, isFalse);
      expect(didPopBranchSubRoute, isFalse);

      expect(find.text('Home'), findsOneWidget);
    });

    testWidgets('PopScope intercepts back button on StatefulShellRoute branch route', (
      WidgetTester tester,
    ) async {
      var didPopShellRouteBuilder = false;
      var didPopBranch = false;
      var didPopBranchSubRoute = false;

      await createGoRouterWithStatefulShellRouteAndPopScopes(
        tester,
        canPopBranch: false,
        onPopShellRouteBuilder: (_, _) => didPopShellRouteBuilder = true,
        onPopBranch: (_, _) => didPopBranch = true,
        onPopBranchSubRoute: (_, _) => didPopBranchSubRoute = true,
      );

      expect(find.text('Home'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      // Verify that PopScope intercepted the back button
      expect(didPopShellRouteBuilder, isFalse);
      expect(didPopBranch, isTrue);
      expect(didPopBranchSubRoute, isFalse);

      expect(find.text('Home'), findsOneWidget);
    });

    testWidgets('PopScope intercepts back button on StatefulShellRoute branch sub route', (
      WidgetTester tester,
    ) async {
      var didPopShellRouteBuilder = false;
      var didPopBranch = false;
      var didPopBranchSubRoute = false;

      final GoRouter goRouter = await createGoRouterWithStatefulShellRouteAndPopScopes(
        tester,
        canPopBranchSubRoute: false,
        onPopShellRouteBuilder: (_, _) => didPopShellRouteBuilder = true,
        onPopBranch: (_, _) => didPopBranch = true,
        onPopBranchSubRoute: (_, _) => didPopBranchSubRoute = true,
      );

      goRouter.push('/c/c1');
      await tester.pumpAndSettle();

      expect(find.text('SubRoute'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      // Verify that PopScope intercepted the back button
      expect(didPopShellRouteBuilder, isFalse);
      expect(didPopBranch, isFalse);
      expect(didPopBranchSubRoute, isTrue);

      expect(find.text('SubRoute'), findsOneWidget);
    });

    testWidgets('pops more than matches count should return false', (WidgetTester tester) async {
      final GoRouter goRouter = await createGoRouter(tester)
        ..push('/error');
      await tester.pumpAndSettle();
      await goRouter.routerDelegate.popRoute();
      expect(await goRouter.routerDelegate.popRoute(), isFalse);
    });

    testWidgets('throw if nothing to pop', (WidgetTester tester) async {
      final rootKey = GlobalKey<NavigatorState>();
      final navKey = GlobalKey<NavigatorState>();
      final GoRouter goRouter = await createRouter(<RouteBase>[
        ShellRoute(
          navigatorKey: rootKey,
          builder: (_, _, Widget child) => child,
          routes: <RouteBase>[
            ShellRoute(
              parentNavigatorKey: rootKey,
              navigatorKey: navKey,
              builder: (_, _, Widget child) => child,
              routes: <RouteBase>[
                GoRoute(
                  path: '/',
                  parentNavigatorKey: navKey,
                  builder: (_, _) => const Text('Home'),
                ),
              ],
            ),
          ],
        ),
      ], tester);
      await tester.pumpAndSettle();
      expect(find.text('Home'), findsOneWidget);
      String? message;
      try {
        goRouter.pop();
      } on GoError catch (e) {
        message = e.message;
      }
      expect(message, 'There is nothing to pop');
    });

    testWidgets('poproute return false if nothing to pop', (WidgetTester tester) async {
      final rootKey = GlobalKey<NavigatorState>();
      final navKey = GlobalKey<NavigatorState>();
      final GoRouter goRouter = await createRouter(<RouteBase>[
        ShellRoute(
          navigatorKey: rootKey,
          builder: (_, _, Widget child) => child,
          routes: <RouteBase>[
            ShellRoute(
              parentNavigatorKey: rootKey,
              navigatorKey: navKey,
              builder: (_, _, Widget child) => child,
              routes: <RouteBase>[
                GoRoute(
                  path: '/',
                  parentNavigatorKey: navKey,
                  builder: (_, _) => const Text('Home'),
                ),
              ],
            ),
          ],
        ),
      ], tester);
      expect(await goRouter.routerDelegate.popRoute(), isFalse);
    });

    testWidgets('popRoute does not throw when a shell navigator is not mounted', (
      WidgetTester tester,
    ) async {
      final shellNavigatorKey = GlobalKey<NavigatorState>();
      final GoRouter goRouter = await createRouter(<RouteBase>[
        ShellRoute(
          navigatorKey: shellNavigatorKey,
          // Does not build `child`, so the shell navigator is never mounted.
          builder: (_, _, Widget child) => const Text('Shell'),
          routes: <RouteBase>[GoRoute(path: '/', builder: (_, _) => const Text('Home'))],
        ),
      ], tester);
      await tester.pumpAndSettle();

      expect(find.text('Shell'), findsOneWidget);
      expect(shellNavigatorKey.currentState, isNull);
      expect(await goRouter.routerDelegate.popRoute(), isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('popRoute does not pop a stale parent route after go() to a ShellRoute', (
      WidgetTester tester,
    ) async {
      final GoRouter goRouter = await createRouter(<RouteBase>[
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        GoRoute(path: '/second', builder: (_, _) => const Text('Second')),
        ShellRoute(
          builder: (_, _, Widget child) => child,
          routes: <RouteBase>[
            GoRoute(path: '/dashboard', builder: (_, _) => const Text('Dashboard')),
          ],
        ),
      ], tester);

      unawaited(goRouter.push<void>('/second'));
      await tester.pumpAndSettle();

      // Replaces the configuration synchronously, before the next build mounts
      // the shell navigator. The root navigator still holds / and /second.
      goRouter.go('/dashboard');

      expect(goRouter.canPop(), isFalse);
      expect(await goRouter.routerDelegate.popRoute(), isFalse);
      await tester.pumpAndSettle();
      expect(find.text('Dashboard'), findsOneWidget);
      expect(goRouter.state.uri.path, '/dashboard');
    });

    testWidgets('popRoute does not pop a stale parent route after go() to a StatefulShellRoute', (
      WidgetTester tester,
    ) async {
      final GoRouter goRouter = await createGoRouterWithStatefulShellRoute(tester);

      unawaited(goRouter.push<void>('/a'));
      await tester.pumpAndSettle();

      goRouter.go('/c');

      expect(await goRouter.routerDelegate.popRoute(), isFalse);
      await tester.pumpAndSettle();
      expect(goRouter.state.uri.path, '/c');
    });

    testWidgets('popRoute does not pop a pushed ShellRoute whose navigator is not mounted', (
      WidgetTester tester,
    ) async {
      final GoRouter goRouter = await createRouter(<RouteBase>[
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        ShellRoute(
          // Shows a placeholder instead of `child`, for example while loading.
          builder: (_, _, Widget child) => const Text('Loading'),
          routes: <RouteBase>[
            GoRoute(
              path: '/dashboard',
              builder: (_, _) => const Text('Dashboard'),
              routes: <RouteBase>[
                GoRoute(path: 'details', builder: (_, _) => const Text('Details')),
              ],
            ),
          ],
        ),
      ], tester);

      unawaited(goRouter.push<void>('/dashboard/details'));
      await tester.pumpAndSettle();
      expect(find.text('Loading'), findsOneWidget);

      // The whole shell route must not be popped from the root navigator.
      expect(goRouter.canPop(), isFalse);
      expect(await goRouter.routerDelegate.popRoute(), isFalse);
      await tester.pumpAndSettle();
      expect(find.text('Loading'), findsOneWidget);
      expect(goRouter.state.uri.path, '/dashboard/details');
    });

    testWidgets('popRoute does not call onExit while a shell navigator is not mounted', (
      WidgetTester tester,
    ) async {
      var onExitCalled = false;
      final GoRouter goRouter = await createRouter(<RouteBase>[
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        GoRoute(path: '/second', builder: (_, _) => const Text('Second')),
        ShellRoute(
          builder: (_, _, Widget child) => child,
          routes: <RouteBase>[
            GoRoute(
              path: '/dashboard',
              builder: (_, _) => const Text('Dashboard'),
              onExit: (_, _) {
                onExitCalled = true;
                return true;
              },
            ),
          ],
        ),
      ], tester);

      unawaited(goRouter.push<void>('/second'));
      await tester.pumpAndSettle();

      goRouter.go('/dashboard');

      expect(await goRouter.routerDelegate.popRoute(), isFalse);
      expect(onExitCalled, isFalse);
    });

    testWidgets(
      'popRoute dismisses a dialog above an outer shell when an inner shell is not mounted',
      (WidgetTester tester) async {
        final outerNavigatorKey = GlobalKey<NavigatorState>();
        final GoRouter goRouter = await createRouter(<RouteBase>[
          ShellRoute(
            navigatorKey: outerNavigatorKey,
            builder: (_, _, Widget child) => child,
            routes: <RouteBase>[
              ShellRoute(
                // Never builds `child`, so the inner shell navigator isn't mounted.
                builder: (_, _, Widget child) => const Text('Loading'),
                routes: <RouteBase>[GoRoute(path: '/', builder: (_, _) => const Text('Home'))],
              ),
            ],
          ),
        ], tester);
        await tester.pumpAndSettle();

        unawaited(
          showDialog<void>(
            context: outerNavigatorKey.currentContext!,
            builder: (_) => const Text('Dialog'),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Dialog'), findsOneWidget);

        expect(goRouter.canPop(), isTrue);
        expect(await goRouter.routerDelegate.popRoute(), isTrue);
        await tester.pumpAndSettle();
        expect(find.text('Dialog'), findsNothing);
      },
    );

    testWidgets('pop throws GoError when a shell navigator is not mounted', (
      WidgetTester tester,
    ) async {
      final shellNavigatorKey = GlobalKey<NavigatorState>();
      final GoRouter goRouter = await createRouter(<RouteBase>[
        ShellRoute(
          navigatorKey: shellNavigatorKey,
          builder: (_, _, Widget child) => const Text('Shell'),
          routes: <RouteBase>[GoRoute(path: '/', builder: (_, _) => const Text('Home'))],
        ),
      ], tester);
      await tester.pumpAndSettle();

      expect(
        goRouter.pop,
        throwsA(
          isA<GoError>().having((GoError e) => e.message, 'message', 'There is nothing to pop'),
        ),
      );
    });
  });

  group('push', () {
    testWidgets('It should return different pageKey when push is called', (
      WidgetTester tester,
    ) async {
      final GoRouter goRouter = await createGoRouter(tester);
      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 1);

      goRouter.push('/a');
      await tester.pumpAndSettle();

      goRouter.push('/a');
      await tester.pumpAndSettle();

      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 3);
      expect(
        goRouter.routerDelegate.currentConfiguration.matches[1].pageKey,
        isNot(equals(goRouter.routerDelegate.currentConfiguration.matches[2].pageKey)),
      );
    });

    testWidgets('It should successfully push a route from outside the the current '
        'StatefulShellRoute', (WidgetTester tester) async {
      final GoRouter goRouter = await createGoRouterWithStatefulShellRoute(tester);
      goRouter.push('/c/c1');
      await tester.pumpAndSettle();
      goRouter.push('/a');
      await tester.pumpAndSettle();
      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 3);
      expect(
        goRouter.routerDelegate.currentConfiguration.matches[1].pageKey,
        isNot(equals(goRouter.routerDelegate.currentConfiguration.matches[2].pageKey)),
      );
    });

    testWidgets('It should successfully push a route that is a descendant of the current '
        'StatefulShellRoute branch', (WidgetTester tester) async {
      final GoRouter goRouter = await createGoRouterWithStatefulShellRoute(tester);
      goRouter.push('/c/c1');
      await tester.pumpAndSettle();

      goRouter.push('/c/c2');
      await tester.pumpAndSettle();

      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 2);
      final shellRouteMatch =
          goRouter.routerDelegate.currentConfiguration.matches.last as ShellRouteMatch;
      expect(shellRouteMatch.matches.length, 2);
      expect(shellRouteMatch.matches[0].pageKey, isNot(equals(shellRouteMatch.matches[1].pageKey)));
    });

    testWidgets('It should successfully push the root of the current StatefulShellRoute '
        'branch upon itself', (WidgetTester tester) async {
      final GoRouter goRouter = await createGoRouterWithStatefulShellRoute(tester);
      goRouter.push('/c');
      await tester.pumpAndSettle();

      goRouter.push('/c');
      await tester.pumpAndSettle();

      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 2);
      final shellRouteMatch =
          goRouter.routerDelegate.currentConfiguration.matches.last as ShellRouteMatch;
      expect(shellRouteMatch.matches.length, 2);
      expect(shellRouteMatch.matches[0].pageKey, isNot(equals(shellRouteMatch.matches[1].pageKey)));
    });
  });

  group('canPop', () {
    testWidgets('It should return false if there is only 1 match in the stack', (
      WidgetTester tester,
    ) async {
      final GoRouter goRouter = await createGoRouter(tester);

      await tester.pumpAndSettle();
      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 1);
      expect(goRouter.routerDelegate.canPop(), false);
    });
    testWidgets('It should return true if there is more than 1 match in the stack', (
      WidgetTester tester,
    ) async {
      final GoRouter goRouter = await createGoRouter(tester)
        ..push('/a');

      await tester.pumpAndSettle();
      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 2);
      expect(goRouter.routerDelegate.canPop(), true);
    });
    testWidgets('It should return false if there are no matches in the stack', (
      WidgetTester tester,
    ) async {
      final goRouter = GoRouter(initialLocation: '/', routes: <GoRoute>[]);
      addTearDown(goRouter.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: goRouter));
      await tester.pumpAndSettle();
      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 0);
      expect(goRouter.routerDelegate.canPop(), false);
    });
  });

  group('pushReplacement', () {
    testWidgets('It should replace the last match with the given one', (WidgetTester tester) async {
      final goRouter = GoRouter(
        initialLocation: '/',
        routes: <GoRoute>[
          GoRoute(path: '/', builder: (_, _) => const SizedBox()),
          GoRoute(path: '/page-0', builder: (_, _) => const SizedBox()),
          GoRoute(path: '/page-1', builder: (_, _) => const SizedBox()),
        ],
      );
      addTearDown(goRouter.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: goRouter));

      goRouter.push('/page-0');

      goRouter.routerDelegate.addListener(expectAsync0(() {}));
      final RouteMatchBase first = goRouter.routerDelegate.currentConfiguration.matches.first;
      final RouteMatch last = goRouter.routerDelegate.currentConfiguration.last;
      goRouter.pushReplacement('/page-1');
      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 2);
      expect(
        goRouter.routerDelegate.currentConfiguration.matches.first,
        first,
        reason: 'The first match should still be in the list of matches',
      );
      expect(
        goRouter.routerDelegate.currentConfiguration.last,
        isNot(last),
        reason: 'The last match should have been removed',
      );
      expect(
        (goRouter.routerDelegate.currentConfiguration.last as ImperativeRouteMatch).matches.uri
            .toString(),
        '/page-1',
        reason: 'The new location should have been pushed',
      );
    });

    testWidgets('It should return different pageKey when pushReplacement is called', (
      WidgetTester tester,
    ) async {
      final GoRouter goRouter = await createGoRouter(tester);
      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 1);
      expect(goRouter.routerDelegate.currentConfiguration.matches[0].pageKey, isNotNull);

      goRouter.push('/a');
      await tester.pumpAndSettle();

      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 2);
      final ValueKey<String> prev =
          goRouter.routerDelegate.currentConfiguration.matches.last.pageKey;

      goRouter.pushReplacement('/a');
      await tester.pumpAndSettle();

      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 2);
      expect(
        goRouter.routerDelegate.currentConfiguration.matches.last.pageKey,
        isNot(equals(prev)),
      );
    });
  });

  group('pushReplacementNamed', () {
    testWidgets('It should replace the last match with the given one', (WidgetTester tester) async {
      final goRouter = GoRouter(
        initialLocation: '/',
        routes: <GoRoute>[
          GoRoute(path: '/', builder: (_, _) => const SizedBox()),
          GoRoute(path: '/page-0', name: 'page0', builder: (_, _) => const SizedBox()),
          GoRoute(path: '/page-1', name: 'page1', builder: (_, _) => const SizedBox()),
        ],
      );
      addTearDown(goRouter.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: goRouter));

      goRouter.pushNamed('page0');

      goRouter.routerDelegate.addListener(expectAsync0(() {}));
      final RouteMatchBase first = goRouter.routerDelegate.currentConfiguration.matches.first;
      final RouteMatch last = goRouter.routerDelegate.currentConfiguration.last;
      goRouter.pushReplacementNamed('page1');
      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 2);
      expect(
        goRouter.routerDelegate.currentConfiguration.matches.first,
        first,
        reason: 'The first match should still be in the list of matches',
      );
      expect(
        goRouter.routerDelegate.currentConfiguration.last,
        isNot(last),
        reason: 'The last match should have been removed',
      );
      expect(
        goRouter.routerDelegate.currentConfiguration.last,
        isA<RouteMatch>().having(
          (RouteMatch match) => match.route.name,
          'match.route.name',
          'page1',
        ),
        reason: 'The new location should have been pushed',
      );
    });
  });

  group('replace', () {
    testWidgets('It should replace the last match with the given one', (WidgetTester tester) async {
      final goRouter = GoRouter(
        initialLocation: '/',
        routes: <GoRoute>[
          GoRoute(path: '/', builder: (_, _) => const SizedBox()),
          GoRoute(path: '/page-0', builder: (_, _) => const SizedBox()),
          GoRoute(path: '/page-1', builder: (_, _) => const SizedBox()),
        ],
      );
      addTearDown(goRouter.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: goRouter));

      goRouter.push('/page-0');

      goRouter.routerDelegate.addListener(expectAsync0(() {}));
      final RouteMatchBase first = goRouter.routerDelegate.currentConfiguration.matches.first;
      final RouteMatch last = goRouter.routerDelegate.currentConfiguration.last;
      goRouter.replace<void>('/page-1');
      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 2);
      expect(
        goRouter.routerDelegate.currentConfiguration.matches.first,
        first,
        reason: 'The first match should still be in the list of matches',
      );
      expect(
        goRouter.routerDelegate.currentConfiguration.last,
        isNot(last),
        reason: 'The last match should have been removed',
      );
      expect(
        (goRouter.routerDelegate.currentConfiguration.last as ImperativeRouteMatch).matches.uri
            .toString(),
        '/page-1',
        reason: 'The new location should have been pushed',
      );
    });

    testWidgets('It should use the same pageKey when replace is called (with the same path)', (
      WidgetTester tester,
    ) async {
      final GoRouter goRouter = await createGoRouter(tester);
      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 1);
      expect(goRouter.routerDelegate.currentConfiguration.matches[0].pageKey, isNotNull);

      goRouter.push('/a');
      await tester.pumpAndSettle();

      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 2);
      final ValueKey<String> prev =
          goRouter.routerDelegate.currentConfiguration.matches.last.pageKey;

      goRouter.replace<void>('/a');
      await tester.pumpAndSettle();

      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 2);
      expect(goRouter.routerDelegate.currentConfiguration.matches.last.pageKey, prev);
    });

    testWidgets('It should use the same pageKey when replace is called (with a different path)', (
      WidgetTester tester,
    ) async {
      final GoRouter goRouter = await createGoRouter(tester);
      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 1);
      expect(goRouter.routerDelegate.currentConfiguration.matches[0].pageKey, isNotNull);

      goRouter.push('/a');
      await tester.pumpAndSettle();

      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 2);
      final ValueKey<String> prev =
          goRouter.routerDelegate.currentConfiguration.matches.last.pageKey;

      goRouter.replace<void>('/');
      await tester.pumpAndSettle();

      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 2);
      expect(goRouter.routerDelegate.currentConfiguration.matches.last.pageKey, prev);
    });
  });

  group('replaceNamed', () {
    Future<GoRouter> createGoRouter(WidgetTester tester, {Listenable? refreshListenable}) async {
      final router = GoRouter(
        initialLocation: '/',
        routes: <GoRoute>[
          GoRoute(path: '/', name: 'home', builder: (_, _) => const SizedBox()),
          GoRoute(path: '/page-0', name: 'page0', builder: (_, _) => const SizedBox()),
          GoRoute(path: '/page-1', name: 'page1', builder: (_, _) => const SizedBox()),
        ],
      );
      addTearDown(router.dispose);
      await tester.pumpWidget(MaterialApp.router(routerConfig: router));
      return router;
    }

    testWidgets('It should replace the last match with the given one', (WidgetTester tester) async {
      final GoRouter goRouter = await createGoRouter(tester);

      goRouter.pushNamed('page0');

      goRouter.routerDelegate.addListener(expectAsync0(() {}));
      final RouteMatchBase first = goRouter.routerDelegate.currentConfiguration.matches.first;
      final RouteMatch last = goRouter.routerDelegate.currentConfiguration.last;
      goRouter.replaceNamed<void>('page1');
      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 2);
      expect(
        goRouter.routerDelegate.currentConfiguration.matches.first,
        first,
        reason: 'The first match should still be in the list of matches',
      );
      expect(
        goRouter.routerDelegate.currentConfiguration.last,
        isNot(last),
        reason: 'The last match should have been removed',
      );
      expect(
        (goRouter.routerDelegate.currentConfiguration.last as ImperativeRouteMatch).matches.uri
            .toString(),
        '/page-1',
        reason: 'The new location should have been pushed',
      );
    });

    testWidgets('It should use the same pageKey when replace is called with the same path', (
      WidgetTester tester,
    ) async {
      final GoRouter goRouter = await createGoRouter(tester);
      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 1);
      expect(goRouter.routerDelegate.currentConfiguration.matches.first.pageKey, isNotNull);

      goRouter.pushNamed('page0');
      await tester.pumpAndSettle();

      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 2);
      final ValueKey<String> prev =
          goRouter.routerDelegate.currentConfiguration.matches.last.pageKey;

      goRouter.replaceNamed<void>('page0');
      await tester.pumpAndSettle();

      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 2);
      expect(goRouter.routerDelegate.currentConfiguration.matches.last.pageKey, prev);
    });

    testWidgets('It should use a new pageKey when replace is called with a different path', (
      WidgetTester tester,
    ) async {
      final GoRouter goRouter = await createGoRouter(tester);
      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 1);
      expect(goRouter.routerDelegate.currentConfiguration.matches.first.pageKey, isNotNull);

      goRouter.pushNamed('page0');
      await tester.pumpAndSettle();

      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 2);
      final ValueKey<String> prev =
          goRouter.routerDelegate.currentConfiguration.matches.last.pageKey;

      goRouter.replaceNamed<void>('home');
      await tester.pumpAndSettle();

      expect(goRouter.routerDelegate.currentConfiguration.matches.length, 2);
      expect(goRouter.routerDelegate.currentConfiguration.matches.last.pageKey, prev);
    });
  });

  testWidgets('dispose unsubscribes from refreshListenable', (WidgetTester tester) async {
    final refreshListenable = FakeRefreshListenable();
    addTearDown(refreshListenable.dispose);

    final GoRouter goRouter = await createGoRouter(
      tester,
      refreshListenable: refreshListenable,
      dispose: false,
    );
    await tester.pumpWidget(Container());
    goRouter.dispose();
    expect(refreshListenable.unsubscribed, true);
  });
}

class FakeRefreshListenable extends ChangeNotifier {
  bool unsubscribed = false;

  @override
  void removeListener(VoidCallback listener) {
    unsubscribed = true;
    super.removeListener(listener);
  }
}

class DummyStatefulWidget extends StatefulWidget {
  const DummyStatefulWidget({super.key});

  @override
  State<DummyStatefulWidget> createState() => _DummyStatefulWidgetState();
}

class _DummyStatefulWidgetState extends State<DummyStatefulWidget> {
  @override
  Widget build(BuildContext context) => Container();
}
