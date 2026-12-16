// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:go_router/src/state.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

void main() {
  group('GoRouterState from context', () {
    // Regression coverage for https://github.com/flutter/flutter/issues/197930.
    for (final useShell in <bool>[false, true]) {
      for (final readBeforeExit in <bool>[false, true]) {
        final navigator = useShell ? 'shell' : 'root';
        testWidgets(
          readBeforeExit
              ? 'cached state remains available during $navigator exit'
              : 'first state lookup during $navigator exit reports missing state',
          (WidgetTester tester) async {
            final showState = ValueNotifier<bool>(readBeforeExit);
            addTearDown(showState.dispose);
            final home = GoRoute(
              path: '/',
              builder: (_, _) => const Text('home'),
              routes: <RouteBase>[
                GoRoute(
                  path: 'details',
                  builder: (_, _) => ValueListenableBuilder<bool>(
                    valueListenable: showState,
                    builder: (BuildContext context, bool show, Widget? child) {
                      return show
                          ? Text(GoRouterState.of(context).uri.path)
                          : const Text('waiting');
                    },
                  ),
                ),
              ],
            );
            final GoRouter router = await createRouter(<RouteBase>[
              if (useShell)
                ShellRoute(builder: (_, _, Widget child) => child, routes: <RouteBase>[home])
              else
                home,
            ], tester);
            router.push('/details');
            await tester.pumpAndSettle();
            expect(find.text(readBeforeExit ? '/details' : 'waiting'), findsOneWidget);

            router.pop();
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 50));
            expect(find.text(readBeforeExit ? '/details' : 'waiting'), findsOneWidget);

            showState.value = true;
            await tester.pump();
            if (readBeforeExit) {
              expect(tester.takeException(), isNull);
              expect(find.text('/details'), findsOneWidget);
            } else {
              expect(tester.takeException(), isA<GoError>());
            }
            await tester.pumpAndSettle();
            expect(find.text('home'), findsOneWidget);
          },
        );
      }
    }

    testWidgets('reports missing state for a shell navigator context', (WidgetTester tester) async {
      final navigatorKey = GlobalKey<NavigatorState>();
      await createRouter(<RouteBase>[
        ShellRoute(
          navigatorKey: navigatorKey,
          builder: (_, _, Widget child) => child,
          routes: <RouteBase>[GoRoute(path: '/', builder: (_, _) => const Text('home'))],
        ),
      ], tester);

      expect(() => GoRouterState.of(navigatorKey.currentContext!), throwsA(isA<GoError>()));
    });

    testWidgets('works in builder', (WidgetTester tester) async {
      final routes = <GoRoute>[
        GoRoute(
          path: '/',
          builder: (BuildContext context, _) {
            final GoRouterState state = GoRouterState.of(context);
            return Text('/ ${state.uri.queryParameters['p']}');
          },
        ),
        GoRoute(
          path: '/a',
          builder: (BuildContext context, _) {
            final GoRouterState state = GoRouterState.of(context);
            return Text('/a ${state.uri.queryParameters['p']}');
          },
        ),
      ];
      final GoRouter router = await createRouter(routes, tester);
      router.go('/?p=123');
      await tester.pumpAndSettle();
      expect(find.text('/ 123'), findsOneWidget);

      router.go('/a?p=456');
      await tester.pumpAndSettle();
      expect(find.text('/a 456'), findsOneWidget);
    });

    testWidgets('works in subtree', (WidgetTester tester) async {
      final routes = <GoRoute>[
        GoRoute(
          path: '/',
          builder: (_, _) {
            return Builder(
              builder: (BuildContext context) {
                return Text('1 ${GoRouterState.of(context).uri.path}');
              },
            );
          },
          routes: <GoRoute>[
            GoRoute(
              path: 'a',
              builder: (_, _) {
                return Builder(
                  builder: (BuildContext context) {
                    return Text('2 ${GoRouterState.of(context).uri.path}');
                  },
                );
              },
            ),
          ],
        ),
      ];
      final GoRouter router = await createRouter(routes, tester);
      router.go('/');
      await tester.pumpAndSettle();
      expect(find.text('1 /'), findsOneWidget);

      router.go('/a');
      await tester.pumpAndSettle();
      expect(find.text('2 /a'), findsOneWidget);
      // The query parameter is removed, so is the location in first page.
      expect(find.text('1 /a', skipOffstage: false), findsOneWidget);
    });

    testWidgets('path parameter persists after page is popped', (WidgetTester tester) async {
      final routes = <GoRoute>[
        GoRoute(
          path: '/',
          builder: (_, _) {
            return Builder(
              builder: (BuildContext context) {
                return Text('1 ${GoRouterState.of(context).uri.path}');
              },
            );
          },
          routes: <GoRoute>[
            GoRoute(
              path: ':id',
              builder: (_, _) {
                return Builder(
                  builder: (BuildContext context) {
                    return Text('2 ${GoRouterState.of(context).pathParameters['id']}');
                  },
                );
              },
            ),
          ],
        ),
      ];
      final GoRouter router = await createRouter(routes, tester);
      await tester.pumpAndSettle();
      expect(find.text('1 /'), findsOneWidget);

      router.go('/123');
      await tester.pumpAndSettle();
      expect(find.text('2 123'), findsOneWidget);
      router.pop();
      await tester.pump();
      // Page 2 is in popping animation but should still be on screen with the
      // correct path parameter.
      expect(find.text('2 123'), findsOneWidget);
    });

    testWidgets('registry retains GoRouterState for exiting route', (WidgetTester tester) async {
      final key = UniqueKey();
      final routes = <GoRoute>[
        GoRoute(
          path: '/',
          builder: (_, _) {
            return Builder(
              builder: (BuildContext context) {
                return Text(GoRouterState.of(context).uri.path);
              },
            );
          },
          routes: <GoRoute>[
            GoRoute(
              path: 'a',
              builder: (_, _) {
                return Builder(
                  builder: (BuildContext context) {
                    return Text(key: key, GoRouterState.of(context).uri.path);
                  },
                );
              },
            ),
          ],
        ),
      ];
      final GoRouter router = await createRouter(routes, tester, initialLocation: '/a');
      expect(tester.widget<Text>(find.byKey(key)).data, '/a');
      final GoRouterStateRegistry registry = tester
          .widget<GoRouterStateRegistryScope>(find.byType(GoRouterStateRegistryScope))
          .notifier!;
      expect(registry.registry.length, 2);
      router.go('/');
      await tester.pump();
      expect(registry.registry.length, 2);
      // should retain the same location even if the location has changed.
      expect(tester.widget<Text>(find.byKey(key)).data, '/a');

      // Finish the pop animation.
      await tester.pumpAndSettle();
      expect(registry.registry.length, 1);
      expect(find.byKey(key), findsNothing);
    });

    testWidgets('imperative pop clears out registry', (WidgetTester tester) async {
      final key = UniqueKey();
      final nav = GlobalKey<NavigatorState>();
      final routes = <GoRoute>[
        GoRoute(
          path: '/',
          builder: (_, _) {
            return Builder(
              builder: (BuildContext context) {
                return Text(GoRouterState.of(context).uri.path);
              },
            );
          },
          routes: <GoRoute>[
            GoRoute(
              path: 'a',
              builder: (_, _) {
                return Builder(
                  builder: (BuildContext context) {
                    return Text(key: key, GoRouterState.of(context).uri.path);
                  },
                );
              },
            ),
          ],
        ),
      ];
      await createRouter(routes, tester, initialLocation: '/a', navigatorKey: nav);
      expect(tester.widget<Text>(find.byKey(key)).data, '/a');
      final GoRouterStateRegistry registry = tester
          .widget<GoRouterStateRegistryScope>(find.byType(GoRouterStateRegistryScope))
          .notifier!;
      expect(registry.registry.length, 2);
      nav.currentState!.pop();
      await tester.pump();
      expect(registry.registry.length, 2);
      // should retain the same location even if the location has changed.
      expect(tester.widget<Text>(find.byKey(key)).data, '/a');

      // Finish the pop animation.
      await tester.pumpAndSettle();
      expect(registry.registry.length, 1);
      expect(find.byKey(key), findsNothing);
    });

    testWidgets('GoRouterState look up should be resilient when there is a nested navigator.', (
      WidgetTester tester,
    ) async {
      final routes = <GoRoute>[
        GoRoute(
          path: '/',
          builder: (_, _) {
            return Scaffold(
              appBar: AppBar(),
              body: Navigator(
                pages: <Page<void>>[
                  MaterialPage<void>(
                    child: Builder(
                      builder: (BuildContext context) {
                        return Center(child: Text(GoRouterState.of(context).uri.toString()));
                      },
                    ),
                  ),
                ],
                onPopPage: (Route<Object?> route, Object? result) {
                  throw UnimplementedError();
                },
              ),
            );
          },
        ),
      ];
      await createRouter(routes, tester);
      expect(find.text('/'), findsOneWidget);
    });

    testWidgets('GoRouterState topRoute accessible from StatefulShellRoute', (
      WidgetTester tester,
    ) async {
      final rootNavigatorKey = GlobalKey<NavigatorState>();
      final shellNavigatorKey = GlobalKey<NavigatorState>();
      final routes = <RouteBase>[
        ShellRoute(
          navigatorKey: shellNavigatorKey,
          builder: (BuildContext context, GoRouterState state, Widget child) {
            return Scaffold(
              body: Column(
                children: <Widget>[
                  const Text('Screen 0'),
                  Expanded(child: child),
                ],
              ),
            );
          },
          routes: <RouteBase>[
            GoRoute(
              name: 'root',
              path: '/',
              builder: (BuildContext context, GoRouterState state) {
                return const Scaffold(body: Text('Screen 1'));
              },
              routes: <RouteBase>[
                StatefulShellRoute.indexedStack(
                  parentNavigatorKey: rootNavigatorKey,
                  builder:
                      (
                        BuildContext context,
                        GoRouterState state,
                        StatefulNavigationShell navigationShell,
                      ) {
                        final String? routeName = GoRouterState.of(context).topRoute?.name;
                        final String title = switch (routeName) {
                          'a' => 'A',
                          'b' => 'B',
                          _ => 'Unknown',
                        };
                        return Column(
                          children: <Widget>[
                            Text(title),
                            Expanded(child: navigationShell),
                          ],
                        );
                      },
                  branches: <StatefulShellBranch>[
                    StatefulShellBranch(
                      routes: <RouteBase>[
                        GoRoute(
                          name: 'a',
                          path: 'a',
                          builder: (BuildContext context, GoRouterState state) {
                            return const Scaffold(body: Text('Screen 2'));
                          },
                        ),
                      ],
                    ),
                    StatefulShellBranch(
                      routes: <RouteBase>[
                        GoRoute(
                          name: 'b',
                          path: 'b',
                          builder: (BuildContext context, GoRouterState state) {
                            return const Scaffold(body: Text('Screen 2'));
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ];
      final GoRouter router = await createRouter(
        routes,
        tester,
        initialLocation: '/a',
        navigatorKey: rootNavigatorKey,
      );
      expect(find.text('A'), findsOneWidget);

      router.go('/b');
      await tester.pumpAndSettle();
      expect(find.text('B'), findsOneWidget);
    });

    testWidgets('metadata inherits, overrides, and defaults to empty map', (
      WidgetTester tester,
    ) async {
      GoRouterState? inheritedState;
      GoRouterState? overriddenState;
      GoRouterState? emptyState;

      final routes = <RouteBase>[
        GoRoute(
          path: '/',
          metadata: const <String, dynamic>{'fromParent': 'yes', 'shared': 'parent'},
          builder: (_, _) => const SizedBox.shrink(),
          routes: <RouteBase>[
            GoRoute(
              path: 'inherit',
              builder: (BuildContext context, GoRouterState state) {
                inheritedState = state;
                return const Text('inherit');
              },
            ),
            GoRoute(
              path: 'override',
              metadata: const <String, dynamic>{'shared': 'child', 'childOnly': true},
              builder: (BuildContext context, GoRouterState state) {
                overriddenState = state;
                return const Text('override');
              },
            ),
          ],
        ),
        GoRoute(
          path: '/empty',
          builder: (BuildContext context, GoRouterState state) {
            emptyState = state;
            return const Text('empty');
          },
        ),
      ];

      final GoRouter router = await createRouter(routes, tester);

      router.go('/inherit');
      await tester.pumpAndSettle();
      expect(inheritedState, isNotNull);
      expect(inheritedState!.metadata, const <String, dynamic>{
        'fromParent': 'yes',
        'shared': 'parent',
      });

      router.go('/override');
      await tester.pumpAndSettle();
      expect(overriddenState, isNotNull);
      expect(overriddenState!.metadata, const <String, dynamic>{
        'fromParent': 'yes',
        'shared': 'child',
        'childOnly': true,
      });

      router.go('/empty');
      await tester.pumpAndSettle();
      expect(emptyState, isNotNull);
      expect(emptyState!.metadata, isEmpty);
      expect(emptyState!.metadata, isNotNull);
    });

    testWidgets('metadata is accumulated through nested shell routes', (WidgetTester tester) async {
      GoRouterState? shellState;
      GoRouterState? leafState;

      final routes = <RouteBase>[
        GoRoute(
          path: '/',
          metadata: const <String, dynamic>{'section': 'root', 'shared': 'root'},
          builder: (_, _) => const SizedBox.shrink(),
          routes: <RouteBase>[
            ShellRoute(
              metadata: const <String, dynamic>{'shell': true, 'shared': 'shell'},
              builder: (BuildContext context, GoRouterState state, Widget child) {
                shellState = state;
                return child;
              },
              routes: <RouteBase>[
                GoRoute(
                  path: 'details',
                  metadata: const <String, dynamic>{'page': 'details', 'shared': 'leaf'},
                  builder: (BuildContext context, GoRouterState state) {
                    leafState = state;
                    return const Text('details');
                  },
                ),
              ],
            ),
          ],
        ),
      ];

      final GoRouter router = await createRouter(routes, tester);
      router.go('/details');
      await tester.pumpAndSettle();

      expect(shellState, isNotNull);
      expect(shellState!.metadata, const <String, dynamic>{
        'section': 'root',
        'shared': 'shell',
        'shell': true,
      });
      expect(leafState, isNotNull);
      expect(leafState!.metadata, const <String, dynamic>{
        'section': 'root',
        'shared': 'leaf',
        'shell': true,
        'page': 'details',
      });
      expect(router.state.metadata, leafState!.metadata);
    });

    testWidgets('metadata is available to redirects and onExit', (WidgetTester tester) async {
      Map<String, dynamic>? redirectMetadata;
      Map<String, dynamic>? onExitMetadata;

      final routes = <RouteBase>[
        GoRoute(
          path: '/',
          metadata: const <String, dynamic>{'section': 'root'},
          builder: (_, _) => const Text('home'),
          routes: <RouteBase>[
            GoRoute(
              path: 'redirect',
              metadata: const <String, dynamic>{'source': 'redirect'},
              redirect: (BuildContext context, GoRouterState state) {
                redirectMetadata = state.metadata;
                return '/guarded';
              },
            ),
            GoRoute(
              path: 'guarded',
              metadata: const <String, dynamic>{'page': 'guarded'},
              builder: (_, _) => const Text('guarded'),
              onExit: (BuildContext context, GoRouterState state) {
                onExitMetadata = state.metadata;
                return true;
              },
            ),
          ],
        ),
      ];

      final GoRouter router = await createRouter(routes, tester);
      router.go('/redirect');
      await tester.pumpAndSettle();

      expect(redirectMetadata, const <String, dynamic>{'section': 'root', 'source': 'redirect'});
      expect(find.text('guarded'), findsOneWidget);

      router.go('/');
      await tester.pumpAndSettle();
      expect(onExitMetadata, const <String, dynamic>{'section': 'root', 'page': 'guarded'});
    });

    testWidgets('metadata is available after imperative push', (WidgetTester tester) async {
      GoRouterState? pushedState;

      final routes = <RouteBase>[
        GoRoute(
          path: '/',
          metadata: const <String, dynamic>{'fromParent': true, 'presentation': 'base'},
          builder: (BuildContext context, GoRouterState state) {
            return const Text('home');
          },
          routes: <RouteBase>[
            GoRoute(
              path: 'push',
              metadata: const <String, dynamic>{'presentation': 'pushed', 'fromChild': true},
              builder: (BuildContext context, GoRouterState state) {
                pushedState = state;
                return const Text('push');
              },
            ),
          ],
        ),
      ];

      final GoRouter router = await createRouter(routes, tester);
      expect(find.text('home'), findsOneWidget);

      router.push('/push');
      await tester.pumpAndSettle();

      expect(pushedState, isNotNull);
      expect(pushedState!.metadata, const <String, dynamic>{
        'fromParent': true,
        'presentation': 'pushed',
        'fromChild': true,
      });
    });
  });
}
