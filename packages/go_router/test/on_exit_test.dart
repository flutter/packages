// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('back button works synchronously', (WidgetTester tester) async {
    var allow = false;
    final home = UniqueKey();
    final page1 = UniqueKey();
    final routes = <GoRoute>[
      GoRoute(
        path: '/',
        builder: (BuildContext context, GoRouterState state) => DummyScreen(key: home),
        routes: <GoRoute>[
          GoRoute(
            path: '1',
            builder: (BuildContext context, GoRouterState state) => DummyScreen(key: page1),
            onExit: (BuildContext context, GoRouterState state) {
              return allow;
            },
          ),
        ],
      ),
    ];

    final GoRouter router = await createRouter(routes, tester, initialLocation: '/1');
    expect(find.byKey(page1), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(page1), findsOneWidget);

    allow = true;
    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(home), findsOneWidget);
  });

  testWidgets('context.go works synchronously', (WidgetTester tester) async {
    var allow = false;
    final home = UniqueKey();
    final page1 = UniqueKey();
    final routes = <GoRoute>[
      GoRoute(
        path: '/',
        builder: (BuildContext context, GoRouterState state) => DummyScreen(key: home),
      ),
      GoRoute(
        path: '/1',
        builder: (BuildContext context, GoRouterState state) => DummyScreen(key: page1),
        onExit: (BuildContext context, GoRouterState state) {
          return allow;
        },
      ),
    ];

    final GoRouter router = await createRouter(routes, tester, initialLocation: '/1');
    expect(find.byKey(page1), findsOneWidget);

    router.go('/');
    await tester.pumpAndSettle();
    expect(find.byKey(page1), findsOneWidget);

    allow = true;
    router.go('/');
    await tester.pumpAndSettle();
    expect(find.byKey(home), findsOneWidget);
  });

  testWidgets('back button works asynchronously', (WidgetTester tester) async {
    var allow = Completer<bool>();
    final home = UniqueKey();
    final page1 = UniqueKey();
    final routes = <GoRoute>[
      GoRoute(
        path: '/',
        builder: (BuildContext context, GoRouterState state) => DummyScreen(key: home),
        routes: <GoRoute>[
          GoRoute(
            path: '1',
            builder: (BuildContext context, GoRouterState state) => DummyScreen(key: page1),
            onExit: (BuildContext context, GoRouterState state) async {
              return allow.future;
            },
          ),
        ],
      ),
    ];

    final GoRouter router = await createRouter(routes, tester, initialLocation: '/1');
    expect(find.byKey(page1), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(page1), findsOneWidget);

    allow.complete(false);
    await tester.pumpAndSettle();
    expect(find.byKey(page1), findsOneWidget);

    allow = Completer<bool>();
    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(page1), findsOneWidget);

    allow.complete(true);
    await tester.pumpAndSettle();
    expect(find.byKey(home), findsOneWidget);
  });

  testWidgets('context.go works asynchronously', (WidgetTester tester) async {
    var allow = Completer<bool>();
    final home = UniqueKey();
    final page1 = UniqueKey();
    final routes = <GoRoute>[
      GoRoute(
        path: '/',
        builder: (BuildContext context, GoRouterState state) => DummyScreen(key: home),
      ),
      GoRoute(
        path: '/1',
        builder: (BuildContext context, GoRouterState state) => DummyScreen(key: page1),
        onExit: (BuildContext context, GoRouterState state) async {
          return allow.future;
        },
      ),
    ];

    final GoRouter router = await createRouter(routes, tester, initialLocation: '/1');
    expect(find.byKey(page1), findsOneWidget);

    router.go('/');
    await tester.pumpAndSettle();
    expect(find.byKey(page1), findsOneWidget);

    allow.complete(false);
    await tester.pumpAndSettle();
    expect(find.byKey(page1), findsOneWidget);

    allow = Completer<bool>();
    router.go('/');
    await tester.pumpAndSettle();
    expect(find.byKey(page1), findsOneWidget);

    allow.complete(true);
    await tester.pumpAndSettle();
    expect(find.byKey(home), findsOneWidget);
  });

  testWidgets('android back button respects the last route.', (WidgetTester tester) async {
    var allow = false;
    final home = UniqueKey();
    final routes = <GoRoute>[
      GoRoute(
        path: '/',
        builder: (BuildContext context, GoRouterState state) => DummyScreen(key: home),
        onExit: (BuildContext context, GoRouterState state) {
          return allow;
        },
      ),
    ];

    final GoRouter router = await createRouter(routes, tester);
    expect(find.byKey(home), findsOneWidget);

    // Not allow system pop.
    expect(await router.routerDelegate.popRoute(), true);

    allow = true;
    expect(await router.routerDelegate.popRoute(), false);
  });

  testWidgets('android back button respects the last route. async', (WidgetTester tester) async {
    var allow = false;
    final home = UniqueKey();
    final routes = <GoRoute>[
      GoRoute(
        path: '/',
        builder: (BuildContext context, GoRouterState state) => DummyScreen(key: home),
        onExit: (BuildContext context, GoRouterState state) async {
          return allow;
        },
      ),
    ];

    final GoRouter router = await createRouter(routes, tester);
    expect(find.byKey(home), findsOneWidget);

    // Not allow system pop.
    expect(await router.routerDelegate.popRoute(), true);

    allow = true;
    expect(await router.routerDelegate.popRoute(), false);
  });

  testWidgets('android back button respects the last route with shell route.', (
    WidgetTester tester,
  ) async {
    var allow = false;
    final home = UniqueKey();
    final routes = <RouteBase>[
      ShellRoute(
        builder: (_, _, Widget child) => child,
        routes: <RouteBase>[
          GoRoute(
            path: '/',
            builder: (BuildContext context, GoRouterState state) => DummyScreen(key: home),
            onExit: (BuildContext context, GoRouterState state) {
              return allow;
            },
          ),
        ],
      ),
    ];

    final GoRouter router = await createRouter(routes, tester);
    expect(find.byKey(home), findsOneWidget);

    // Not allow system pop.
    expect(await router.routerDelegate.popRoute(), true);

    allow = true;
    expect(await router.routerDelegate.popRoute(), false);
  });

  testWidgets('It should provide the correct uri to the onExit callback', (
    WidgetTester tester,
  ) async {
    final home = UniqueKey();
    final page1 = UniqueKey();
    final page2 = UniqueKey();
    final page3 = UniqueKey();
    late final GoRouterState onExitState1;
    late final GoRouterState onExitState2;
    late final GoRouterState onExitState3;
    final routes = <GoRoute>[
      GoRoute(
        path: '/',
        builder: (BuildContext context, GoRouterState state) => DummyScreen(key: home),
        routes: <GoRoute>[
          GoRoute(
            path: '1',
            builder: (BuildContext context, GoRouterState state) => DummyScreen(key: page1),
            onExit: (BuildContext context, GoRouterState state) {
              onExitState1 = state;
              return true;
            },
            routes: <GoRoute>[
              GoRoute(
                path: '2',
                builder: (BuildContext context, GoRouterState state) => DummyScreen(key: page2),
                onExit: (BuildContext context, GoRouterState state) {
                  onExitState2 = state;
                  return true;
                },
                routes: <GoRoute>[
                  GoRoute(
                    path: '3',
                    builder: (BuildContext context, GoRouterState state) => DummyScreen(key: page3),
                    onExit: (BuildContext context, GoRouterState state) {
                      onExitState3 = state;
                      return true;
                    },
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    ];

    final GoRouter router = await createRouter(routes, tester, initialLocation: '/1/2/3');
    expect(find.byKey(page3), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(page2), findsOneWidget);

    expect(onExitState3.uri.toString(), '/1/2/3');

    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(page1), findsOneWidget);
    expect(onExitState2.uri.toString(), '/1/2');

    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(home), findsOneWidget);
    expect(onExitState1.uri.toString(), '/1');
  });

  testWidgets('It should provide the correct path parameters to the onExit callback', (
    WidgetTester tester,
  ) async {
    final page0 = UniqueKey();
    final page1 = UniqueKey();
    final page2 = UniqueKey();
    final page3 = UniqueKey();
    late final GoRouterState onExitState1;
    late final GoRouterState onExitState2;
    late final GoRouterState onExitState3;
    final routes = <GoRoute>[
      GoRoute(
        path: '/route-0/:id0',
        builder: (BuildContext context, GoRouterState state) => DummyScreen(key: page0),
      ),
      GoRoute(
        path: '/route-1/:id1',
        builder: (BuildContext context, GoRouterState state) => DummyScreen(key: page1),
        onExit: (BuildContext context, GoRouterState state) {
          onExitState1 = state;
          return true;
        },
      ),
      GoRoute(
        path: '/route-2/:id2',
        builder: (BuildContext context, GoRouterState state) => DummyScreen(key: page2),
        onExit: (BuildContext context, GoRouterState state) {
          onExitState2 = state;
          return true;
        },
      ),
      GoRoute(
        path: '/route-3/:id3',
        builder: (BuildContext context, GoRouterState state) {
          return DummyScreen(key: page3);
        },
        onExit: (BuildContext context, GoRouterState state) {
          onExitState3 = state;
          return true;
        },
      ),
    ];

    final GoRouter router = await createRouter(
      routes,
      tester,
      initialLocation: '/route-0/0?param0=0',
    );
    unawaited(router.push('/route-1/1?param1=1'));
    unawaited(router.push('/route-2/2?param2=2'));
    unawaited(router.push('/route-3/3?param3=3'));

    await tester.pumpAndSettle();
    expect(find.byKey(page3), findsOne);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(page2), findsOne);
    expect(onExitState3.uri.toString(), '/route-3/3?param3=3');
    expect(onExitState3.pathParameters, const <String, String>{'id3': '3'});
    expect(onExitState3.fullPath, '/route-3/:id3');

    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(page1), findsOne);
    expect(onExitState2.uri.toString(), '/route-2/2?param2=2');
    expect(onExitState2.pathParameters, const <String, String>{'id2': '2'});
    expect(onExitState2.fullPath, '/route-2/:id2');

    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(page0), findsOne);
    expect(onExitState1.uri.toString(), '/route-1/1?param1=1');
    expect(onExitState1.pathParameters, const <String, String>{'id1': '1'});
    expect(onExitState1.fullPath, '/route-1/:id1');
  });

  testWidgets('It should provide the correct path parameters to the onExit callback during a go', (
    WidgetTester tester,
  ) async {
    final page0 = UniqueKey();
    final page1 = UniqueKey();
    final page2 = UniqueKey();
    final page3 = UniqueKey();
    late final GoRouterState onExitState0;
    late final GoRouterState onExitState1;
    late final GoRouterState onExitState2;
    final routes = <GoRoute>[
      GoRoute(
        path: '/route-0/:id0',
        builder: (BuildContext context, GoRouterState state) => DummyScreen(key: page0),
        onExit: (BuildContext context, GoRouterState state) {
          onExitState0 = state;
          return true;
        },
      ),
      GoRoute(
        path: '/route-1/:id1',
        builder: (BuildContext context, GoRouterState state) => DummyScreen(key: page1),
        onExit: (BuildContext context, GoRouterState state) {
          onExitState1 = state;
          return true;
        },
      ),
      GoRoute(
        path: '/route-2/:id2',
        builder: (BuildContext context, GoRouterState state) => DummyScreen(key: page2),
        onExit: (BuildContext context, GoRouterState state) {
          onExitState2 = state;
          return true;
        },
      ),
      GoRoute(
        path: '/route-3/:id3',
        builder: (BuildContext context, GoRouterState state) {
          return DummyScreen(key: page3);
        },
      ),
    ];

    final GoRouter router = await createRouter(
      routes,
      tester,
      initialLocation: '/route-0/0?param0=0',
    );
    expect(find.byKey(page0), findsOne);

    router.go('/route-1/1?param1=1');
    await tester.pumpAndSettle();
    expect(find.byKey(page1), findsOne);
    expect(onExitState0.uri.toString(), '/route-0/0?param0=0');
    expect(onExitState0.pathParameters, const <String, String>{'id0': '0'});
    expect(onExitState0.fullPath, '/route-0/:id0');

    router.go('/route-2/2?param2=2');
    await tester.pumpAndSettle();
    expect(find.byKey(page2), findsOne);
    expect(onExitState1.uri.toString(), '/route-1/1?param1=1');
    expect(onExitState1.pathParameters, const <String, String>{'id1': '1'});
    expect(onExitState1.fullPath, '/route-1/:id1');

    router.go('/route-3/3?param3=3');
    await tester.pumpAndSettle();
    expect(find.byKey(page3), findsOne);
    expect(onExitState2.uri.toString(), '/route-2/2?param2=2');
    expect(onExitState2.pathParameters, const <String, String>{'id2': '2'});
    expect(onExitState2.fullPath, '/route-2/:id2');
  });

  // Regression test: pop() with onExit + async redirect must not restore
  // stale configuration.
  testWidgets('pop does not call restore with stale config when route has onExit', (
    WidgetTester tester,
  ) async {
    final homeKey = UniqueKey();
    final detailKey = UniqueKey();

    final GoRouter router = await createRouter(
      <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => DummyScreen(key: homeKey),
          routes: <RouteBase>[
            GoRoute(
              path: 'detail',
              onExit: (_, _) => true,
              builder: (_, _) => DummyScreen(key: detailKey),
            ),
          ],
        ),
      ],
      tester,
      initialLocation: '/detail',
      redirect: (_, GoRouterState state) async {
        // Async redirect — completes in a later microtask.
        await Future<void>.delayed(Duration.zero);
        return null;
      },
    );

    await tester.pumpAndSettle();
    expect(find.byKey(detailKey), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();

    // The detail route should be gone after pop.
    expect(
      find.byKey(detailKey),
      findsNothing,
      reason:
          'Route with onExit should be properly popped '
          'even when async redirect is present',
    );
    expect(find.byKey(homeKey), findsOneWidget);
  });

  // Verify that pop is correctly cancelled when onExit returns false.
  testWidgets('pop is cancelled when onExit returns false', (WidgetTester tester) async {
    final homeKey = UniqueKey();
    final detailKey = UniqueKey();

    final GoRouter router = await createRouter(
      <RouteBase>[
        GoRoute(
          path: '/',
          builder: (_, _) => DummyScreen(key: homeKey),
          routes: <RouteBase>[
            GoRoute(
              path: 'detail',
              onExit: (_, _) => false, // Always prevent leaving.
              builder: (_, _) => DummyScreen(key: detailKey),
            ),
          ],
        ),
      ],
      tester,
      initialLocation: '/detail',
    );

    await tester.pumpAndSettle();
    expect(find.byKey(detailKey), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();

    // Should still be on the detail page.
    expect(find.byKey(detailKey), findsOneWidget);
    expect(find.byKey(homeKey), findsNothing);
  });

  // Regression test for https://github.com/flutter/flutter/issues/137829
  testWidgets('back button works synchronously with ShellRoute', (WidgetTester tester) async {
    var allow = false;
    final home = UniqueKey();
    final page = UniqueKey();
    final routes = <RouteBase>[
      GoRoute(
        path: '/',
        builder: (_, _) => DummyScreen(key: home),
        routes: <RouteBase>[
          ShellRoute(
            builder: (_, _, Widget child) => child,
            routes: <RouteBase>[
              GoRoute(
                path: 'page',
                builder: (_, _) => DummyScreen(key: page),
                onExit: (BuildContext context, GoRouterState state) => allow,
              ),
            ],
          ),
        ],
      ),
    ];

    final GoRouter router = await createRouter(routes, tester, initialLocation: '/page');
    expect(find.byKey(page), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(page), findsOneWidget);

    allow = true;
    router.pop();
    await tester.pumpAndSettle();
    expect(find.byKey(home), findsOneWidget);
  });

  // Regression test for https://github.com/flutter/flutter/issues/137829
  testWidgets('back button works asynchronously with ShellRoute', (WidgetTester tester) async {
    var allow = Completer<bool>();
    final home = UniqueKey();
    final page = UniqueKey();
    final routes = <RouteBase>[
      GoRoute(
        path: '/',
        builder: (_, _) => DummyScreen(key: home),
        routes: <RouteBase>[
          ShellRoute(
            builder: (_, _, Widget child) => child,
            routes: <RouteBase>[
              GoRoute(
                path: 'page',
                builder: (_, _) => DummyScreen(key: page),
                onExit: (BuildContext context, GoRouterState state) async => allow.future,
              ),
            ],
          ),
        ],
      ),
    ];

    final GoRouter router = await createRouter(routes, tester, initialLocation: '/page');
    expect(find.byKey(page), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    allow.complete(false);
    await tester.pumpAndSettle();
    expect(find.byKey(page), findsOneWidget);

    allow = Completer<bool>();
    router.pop();
    await tester.pumpAndSettle();
    allow.complete(true);
    await tester.pumpAndSettle();
    expect(find.byKey(home), findsOneWidget);
  });

  testWidgets('onExit is not called when refreshListenable fires on a pushed route', (
    WidgetTester tester,
  ) async {
    var onExitCount = 0;
    final home = UniqueKey();
    final form = UniqueKey();
    final notifier = ValueNotifier<int>(0);
    addTearDown(notifier.dispose);
    final router = GoRouter(
      initialLocation: '/',
      refreshListenable: notifier,
      routes: <GoRoute>[
        GoRoute(
          path: '/',
          builder: (_, _) => DummyScreen(key: home),
        ),
        GoRoute(
          path: '/form',
          builder: (_, _) => DummyScreen(key: form),
          onExit: (BuildContext context, GoRouterState state) {
            onExitCount++;
            return true;
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));

    unawaited(router.push('/form'));
    await tester.pumpAndSettle();
    expect(find.byKey(form), findsOneWidget);
    expect(onExitCount, 0);

    // onExit is only for a route that leaves the stack, and a refresh keeps the
    // current routes.
    notifier.value++;
    await tester.pumpAndSettle();

    expect(onExitCount, 0);
    expect(find.byKey(form), findsOneWidget);
  });

  _testPushedExtraSurvivesRefresh('Map extra', extraFactory: () => <String, Object?>{'id': 42});
  _testPushedExtraSurvivesRefresh('List extra', extraFactory: () => <Object?>['draft', 42]);
  _testPushedExtraSurvivesRefresh(
    'custom object extra decoded by extraCodec',
    extraFactory: () => _IdentityExtra(42),
    extraCodec: _IdentityExtraCodec(),
  );
  _testPushedExtraSurvivesRefresh(
    'unserializable in-memory extra without extraCodec',
    extraFactory: () => _UnserializableExtra(42),
  );

  testWidgets('live push completer is preserved across a refreshListenable tick', (
    WidgetTester tester,
  ) async {
    final home = UniqueKey();
    final form = UniqueKey();
    final notifier = ValueNotifier<int>(0);
    addTearDown(notifier.dispose);
    final router = GoRouter(
      initialLocation: '/',
      refreshListenable: notifier,
      routes: <GoRoute>[
        GoRoute(
          path: '/',
          builder: (_, _) => DummyScreen(key: home),
        ),
        GoRoute(
          path: '/form',
          builder: (_, _) => DummyScreen(key: form),
          onExit: (BuildContext context, GoRouterState state) => true,
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));

    // Capture completion via a flag first rather than awaiting the future
    // directly: if the refresh orphans the live completer (the bug), the future
    // never completes and `completed` stays false — a synchronous, fail-fast
    // assertion that cannot hang the suite. Only after that fail-fast check do
    // we also await the same future directly, since a Dart future accepts
    // multiple listeners.
    final Future<String?> result = router.push<String>('/form');
    var completed = false;
    Object? completedWith;
    unawaited(
      result.then((Object? value) {
        completed = true;
        completedWith = value;
      }),
    );
    await tester.pumpAndSettle();

    notifier.value++;
    await tester.pumpAndSettle();

    router.pop<String>('result');
    await tester.pumpAndSettle();

    expect(completed, isTrue);
    expect(completedWith, 'result');
    expect(await result, 'result');
  });

  testWidgets('replace() to the same location still completes its future', (
    WidgetTester tester,
  ) async {
    final home = UniqueKey();
    final form = UniqueKey();
    final router = GoRouter(
      initialLocation: '/',
      routes: <GoRoute>[
        GoRoute(
          path: '/',
          builder: (_, _) => DummyScreen(key: home),
        ),
        GoRoute(
          path: '/form',
          builder: (_, _) => DummyScreen(key: form),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));

    unawaited(router.push<String>('/form'));
    await tester.pumpAndSettle();
    expect(find.byKey(form), findsOneWidget);

    // replace() reuses the old match's pageKey and differs only by a new
    // completer, so the completer must stay part of identity — otherwise the new
    // configuration equals the current one, setNewRoutePath no-ops, and the
    // returned future is orphaned.
    var completed = false;
    Object? completedWith;
    unawaited(
      router.replace<String>('/form').then((Object? value) {
        completed = true;
        completedWith = value;
      }),
    );
    await tester.pumpAndSettle();

    router.pop<String>('done');
    await tester.pumpAndSettle();

    expect(completed, isTrue);
    expect(completedWith, 'done');
  });

  testWidgets('a route closed during an async redirect of a refresh stays closed', (
    WidgetTester tester,
  ) async {
    Completer<String?>? redirectCompleter;
    final router = GoRouter(
      initialLocation: '/',
      redirect: (_, _) => redirectCompleter?.future,
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        GoRoute(path: '/form', onExit: (_, _) => true, builder: (_, _) => const Text('Form')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    String? closedWith;
    unawaited(router.push<String>('/form').then((String? value) => closedWith = value));
    await tester.pumpAndSettle();
    expect(find.text('Form'), findsOneWidget);

    redirectCompleter = Completer<String?>();
    router.refresh();
    router.pop<String>('first-close');
    await tester.pump();
    expect(closedWith, 'first-close');

    redirectCompleter.complete();
    await tester.pumpAndSettle();

    expect(find.text('Form'), findsNothing);
    expect(find.text('Home'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (String redirectName, GoRouterRedirect? redirect) in <(String, GoRouterRedirect?)>[
    ('no redirect', null),
    ('a sync redirect', (_, _) => null),
    ('an async redirect', (_, _) async => null),
  ]) {
    for (final (String order, void Function(GoRouter, ValueNotifier<int>) popAndRefresh)
        in <(String, void Function(GoRouter, ValueNotifier<int>))>[
          (
            'pop before refresh',
            (GoRouter router, _) {
              router.pop();
              router.refresh();
            },
          ),
          (
            'pop after refresh',
            (GoRouter router, _) {
              router.refresh();
              router.pop();
            },
          ),
          (
            'pop after refreshListenable notifies',
            (GoRouter router, ValueNotifier<int> notifier) {
              notifier.value++;
              router.pop();
            },
          ),
          (
            'Navigator.pop after refresh',
            (GoRouter router, _) {
              router.refresh();
              router.routerDelegate.navigatorKey.currentState!.pop();
            },
          ),
        ]) {
      testWidgets('$order in the same frame closes the route with $redirectName', (
        WidgetTester tester,
      ) async {
        final notifier = ValueNotifier<int>(0);
        addTearDown(notifier.dispose);
        final router = GoRouter(
          refreshListenable: notifier,
          redirect: redirect,
          routes: <RouteBase>[
            GoRoute(path: '/', builder: (_, _) => const Text('Home')),
            GoRoute(path: '/form', builder: (_, _) => const Text('Form')),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(MaterialApp.router(routerConfig: router));
        await tester.pumpAndSettle();
        var pushCompleted = false;
        unawaited(router.push('/form').then((_) => pushCompleted = true));
        await tester.pumpAndSettle();
        expect(find.text('Form'), findsOneWidget);

        popAndRefresh(router, notifier);
        await tester.pumpAndSettle();

        expect(find.text('Form'), findsNothing);
        expect(find.text('Home'), findsOneWidget);
        expect(pushCompleted, isTrue);
        expect(router.state.uri.toString(), '/');
      });
    }
  }

  testWidgets('browser back restores the prior extra after a same-location replace', (
    WidgetTester tester,
  ) async {
    final List<Map<Object?, Object?>> navigationUpdates = _recordNavigationUpdates(tester);
    final router = GoRouter(
      initialLocation: '/',
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        GoRoute(path: '/form', builder: (_, GoRouterState state) => Text('Form: ${state.extra}')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    unawaited(router.push('/form', extra: 'draft-v1'));
    await tester.pumpAndSettle();
    final Map<Object?, Object?> firstEntry = navigationUpdates.last;

    unawaited(router.replace('/form', extra: 'draft-v2'));
    await tester.pumpAndSettle();
    expect(find.text('Form: draft-v2'), findsOneWidget);

    await _reportBrowserNavigation(router, firstEntry);
    await tester.pumpAndSettle();

    expect(find.text('Form: draft-v1'), findsOneWidget);
  });

  testWidgets('the extra of the base route survives a refreshListenable tick', (
    WidgetTester tester,
  ) async {
    final baseExtra = _UnserializableExtra(1);
    final notifier = ValueNotifier<int>(0);
    addTearDown(notifier.dispose);
    var homeBuilds = 0;
    final router = GoRouter(
      initialLocation: '/',
      initialExtra: baseExtra,
      refreshListenable: notifier,
      routes: <GoRoute>[
        GoRoute(
          path: '/',
          builder: (_, _) {
            homeBuilds++;
            return const Text('Home');
          },
        ),
        GoRoute(path: '/form', builder: (_, _) => const Text('Form')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    expect(router.state.extra, same(baseExtra));

    unawaited(router.push('/form'));
    await tester.pumpAndSettle();
    final RouteMatchList beforeRefresh = router.routerDelegate.currentConfiguration;
    final buildsBeforeRefresh = homeBuilds;

    notifier.value++;
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration, same(beforeRefresh));
    expect(homeBuilds, buildsBeforeRefresh);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);
    expect(router.state.extra, same(baseExtra));
  });

  testWidgets('a pushed extra changed in place survives a refreshListenable tick', (
    WidgetTester tester,
  ) async {
    var onExitCount = 0;
    final draft = <String, Object?>{'draft': 1};
    final notifier = ValueNotifier<int>(0);
    addTearDown(notifier.dispose);
    final router = GoRouter(
      initialLocation: '/',
      refreshListenable: notifier,
      routes: <GoRoute>[
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        GoRoute(
          path: '/form',
          builder: (_, _) => const Text('Form'),
          onExit: (_, _) {
            onExitCount++;
            return true;
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));

    String? result;
    unawaited(router.push<String>('/form', extra: draft).then((String? value) => result = value));
    await tester.pumpAndSettle();

    draft['draft'] = 2;
    notifier.value++;
    await tester.pumpAndSettle();

    expect(onExitCount, 0);
    expect(router.state.extra, same(draft));

    router.pop<String>('saved');
    await tester.pumpAndSettle();
    expect(result, 'saved');
  });

  testWidgets('a shell popped during an async redirect of a refresh stays closed', (
    WidgetTester tester,
  ) async {
    final rootNavigatorKey = GlobalKey<NavigatorState>();
    Completer<String?>? redirectCompleter;
    final router = GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: '/',
      redirect: (_, _) => redirectCompleter?.future,
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        ShellRoute(
          builder: (_, _, Widget child) => child,
          routes: <RouteBase>[
            GoRoute(path: '/shell/a', builder: (_, _) => const Text('A')),
            GoRoute(path: '/shell/b', builder: (_, _) => const Text('B')),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    unawaited(router.push('/shell/a'));
    await tester.pumpAndSettle();
    unawaited(router.push('/shell/b'));
    await tester.pumpAndSettle();
    expect(find.text('B'), findsOneWidget);

    redirectCompleter = Completer<String?>();
    router.refresh();
    rootNavigatorKey.currentState!.pop();
    await tester.pumpAndSettle();

    redirectCompleter.complete();
    await tester.pumpAndSettle();

    expect(find.text('A'), findsNothing);
    expect(find.text('B'), findsNothing);
    expect(find.text('Home'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a route closed while browser back waits on an async onExit closes once', (
    WidgetTester tester,
  ) async {
    final List<Map<Object?, Object?>> navigationUpdates = _recordNavigationUpdates(tester);
    final rootNavigatorKey = GlobalKey<NavigatorState>();
    final exitCompleter = Completer<bool>();
    var bExits = 0;
    final router = GoRouter(
      navigatorKey: rootNavigatorKey,
      initialLocation: '/',
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        GoRoute(path: '/a', builder: (_, _) => const Text('A')),
        GoRoute(
          path: '/b',
          builder: (_, _) => const Text('B'),
          onExit: (_, _) {
            bExits++;
            return bExits == 1 ? exitCompleter.future : true;
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    unawaited(router.push('/a'));
    await tester.pumpAndSettle();
    final Map<Object?, Object?> entryA = navigationUpdates.last;
    unawaited(router.push('/b'));
    await tester.pumpAndSettle();

    unawaited(_reportBrowserNavigation(router, entryA));
    await tester.pump();
    expect(bExits, 1);

    rootNavigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('A'), findsOneWidget);
    rootNavigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);

    // The approved exit completes the browser navigation to the entry of /a.
    exitCompleter.complete(true);
    await tester.pumpAndSettle();
    expect(find.text('A'), findsOneWidget);

    rootNavigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('browser navigation across a routing config change does not reuse closed routes', (
    WidgetTester tester,
  ) async {
    final List<Map<Object?, Object?>> navigationUpdates = _recordNavigationUpdates(tester);
    final rootNavigatorKey = GlobalKey<NavigatorState>();
    final exitCompleter = Completer<bool>();
    var exits = 0;
    final home = GoRoute(path: '/', builder: (_, _) => const Text('Home'));
    final a = GoRoute(path: '/a', builder: (_, _) => const Text('A'));
    final routingConfig = ValueNotifier<RoutingConfig>(
      RoutingConfig(
        routes: <RouteBase>[
          home,
          a,
          GoRoute(
            path: '/b',
            builder: (_, _) => const Text('B'),
            onExit: (_, _) {
              exits++;
              return exits == 1 ? exitCompleter.future : true;
            },
          ),
        ],
      ),
    );
    addTearDown(routingConfig.dispose);
    final router = GoRouter.routingConfig(
      navigatorKey: rootNavigatorKey,
      routingConfig: routingConfig,
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    unawaited(router.push('/a'));
    await tester.pumpAndSettle();
    unawaited(router.push('/b'));
    await tester.pumpAndSettle();
    final Map<Object?, Object?> entry = navigationUpdates.last;

    // Keep the new routing config uncommitted until the browser navigates.
    final redirectCompleter = Completer<String?>();
    routingConfig.value = RoutingConfig(
      redirect: (_, _) => redirectCompleter.future,
      routes: <RouteBase>[
        home,
        a,
        GoRoute(path: '/b', builder: (_, _) => const Text('New B')),
      ],
    );
    await tester.pump();
    unawaited(_reportBrowserNavigation(router, entry));
    redirectCompleter.complete();
    await tester.pump();
    expect(exits, 1);

    rootNavigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    rootNavigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('Home'), findsOneWidget);

    exitCompleter.complete(true);
    await tester.pumpAndSettle();
    expect(find.text('New B'), findsOneWidget);
    rootNavigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('A'), findsOneWidget);
    rootNavigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Home'), findsOneWidget);
  });

  testWidgets('browser navigation to an equal entry restores its saved extra', (
    WidgetTester tester,
  ) async {
    final List<Map<Object?, Object?>> navigationUpdates = _recordNavigationUpdates(tester);
    final router = GoRouter(
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        GoRoute(path: '/form', builder: (_, _) => const Text('Form')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    final draft = <String, Object?>{'draft': 1};
    unawaited(router.push('/form', extra: draft));
    await tester.pumpAndSettle();
    final Map<Object?, Object?> entry = navigationUpdates.last;

    draft['draft'] = 2;
    await _reportBrowserNavigation(router, entry);
    await tester.pumpAndSettle();

    expect(router.state.extra, <String, Object?>{'draft': 1});
  });

  testWidgets('a refresh before a pop is reported keeps the route below', (
    WidgetTester tester,
  ) async {
    final rootNavigatorKey = GlobalKey<NavigatorState>();
    var exits = 0;
    final router = GoRouter(
      navigatorKey: rootNavigatorKey,
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        GoRoute(
          path: '/a',
          builder: (_, _) => const Text('A'),
          onExit: (_, _) {
            exits++;
            return true;
          },
        ),
        GoRoute(path: '/b', builder: (_, _) => const Text('B')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    unawaited(router.push('/a'));
    await tester.pumpAndSettle();
    unawaited(router.push('/b').then((_) => router.refresh()));
    await tester.pumpAndSettle();

    rootNavigatorKey.currentState!.pop();
    await tester.pumpAndSettle();

    expect(exits, 0);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsNothing);
  });

  testWidgets('onExit is not called when a dependency of the redirect changes', (
    WidgetTester tester,
  ) async {
    final dependency = SimpleDependency();
    addTearDown(dependency.dispose);
    var redirects = 0;
    var exits = 0;
    final router = GoRouter(
      redirect: (BuildContext context, _) {
        SimpleDependencyProvider.of(context);
        redirects++;
        return null;
      },
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        GoRoute(
          path: '/form',
          builder: (_, _) => const Text('Form'),
          onExit: (_, _) {
            exits++;
            return true;
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      SimpleDependencyProvider(
        dependency: dependency,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    final extra = _UnserializableExtra(1);
    String? result;
    unawaited(router.push<String>('/form', extra: extra).then((String? value) => result = value));
    await tester.pumpAndSettle();
    final redirectsBeforeChange = redirects;

    dependency.boolProperty = !dependency.boolProperty;
    await tester.pumpAndSettle();

    expect(redirects, greaterThan(redirectsBeforeChange));
    expect(exits, 0);
    expect(router.state.extra, same(extra));
    router.pop('saved');
    await tester.pumpAndSettle();
    expect(result, 'saved');
  });

  testWidgets('onExit is not called when a dependency changes before a pop is reported', (
    WidgetTester tester,
  ) async {
    final dependency = SimpleDependency();
    addTearDown(dependency.dispose);
    final rootNavigatorKey = GlobalKey<NavigatorState>();
    var exits = 0;
    final router = GoRouter(
      navigatorKey: rootNavigatorKey,
      redirect: (BuildContext context, _) {
        SimpleDependencyProvider.of(context);
        return null;
      },
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        GoRoute(
          path: '/a',
          builder: (_, _) => const Text('A'),
          onExit: (_, _) {
            exits++;
            return true;
          },
        ),
        GoRoute(path: '/b', builder: (_, _) => const Text('B')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      SimpleDependencyProvider(
        dependency: dependency,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    unawaited(router.push('/a'));
    await tester.pumpAndSettle();
    unawaited(router.push('/b'));
    await tester.pumpAndSettle();

    rootNavigatorKey.currentState!.pop();
    dependency.boolProperty = !dependency.boolProperty;
    await tester.pumpAndSettle();

    expect(exits, 0);
    expect(find.text('A'), findsOneWidget);
    expect(find.text('B'), findsNothing);
  });

  for (final blocks in <bool>[false, true]) {
    testWidgets(
      'a route closed during a refresh that onEnter ${blocks ? 'blocks' : 'allows'} stays closed',
      (WidgetTester tester) async {
        final rootNavigatorKey = GlobalKey<NavigatorState>();
        var refreshing = false;
        final router = GoRouter(
          navigatorKey: rootNavigatorKey,
          onEnter: (_, _, _, _) => refreshing && blocks ? const Block.stop() : const Allow(),
          routes: <RouteBase>[
            GoRoute(path: '/', builder: (_, _) => const Text('Home')),
            GoRoute(path: '/form', builder: (_, _) => const Text('Form')),
          ],
        );
        addTearDown(router.dispose);
        await tester.pumpWidget(MaterialApp.router(routerConfig: router));
        await tester.pumpAndSettle();

        // Close the route at each microtask of the parse.
        for (var microtasks = 0; microtasks < 10; microtasks++) {
          String? result;
          refreshing = false;
          unawaited(router.push<String>('/form').then((String? value) => result = value));
          await tester.pumpAndSettle();
          expect(find.text('Form'), findsOneWidget);

          refreshing = true;
          router.refresh();
          for (var i = 0; i < microtasks; i++) {
            await Future<void>.value();
          }
          rootNavigatorKey.currentState!.pop('saved');
          await tester.pumpAndSettle();

          expect(result, 'saved');
          expect(find.text('Form'), findsNothing, reason: 'closed after $microtasks microtasks');
          expect(find.text('Home'), findsOneWidget);
        }
      },
    );
  }

  testWidgets('a dependency change keeps a routing config that waits on an async redirect', (
    WidgetTester tester,
  ) async {
    final dependency = SimpleDependency();
    addTearDown(dependency.dispose);
    Completer<String?>? redirectCompleter;
    RoutingConfig createConfig(String formText) {
      return RoutingConfig(
        redirect: (BuildContext context, _) {
          SimpleDependencyProvider.of(context);
          return redirectCompleter?.future;
        },
        routes: <RouteBase>[
          GoRoute(path: '/', builder: (_, _) => const Text('Home')),
          GoRoute(path: '/form', builder: (_, _) => Text(formText)),
        ],
      );
    }

    final routingConfig = ValueNotifier<RoutingConfig>(createConfig('Old form'));
    addTearDown(routingConfig.dispose);
    final router = GoRouter.routingConfig(routingConfig: routingConfig);
    addTearDown(router.dispose);
    await tester.pumpWidget(
      SimpleDependencyProvider(
        dependency: dependency,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
    String? result;
    unawaited(router.push<String>('/form').then((String? value) => result = value));
    await tester.pumpAndSettle();
    expect(find.text('Old form'), findsOneWidget);

    redirectCompleter = Completer<String?>();
    routingConfig.value = createConfig('New form');
    await tester.pump();
    dependency.boolProperty = !dependency.boolProperty;
    await tester.pump();
    redirectCompleter.complete();
    await tester.pumpAndSettle();
    expect(find.text('New form'), findsOneWidget);

    router.pop('saved');
    await tester.pumpAndSettle();
    expect(result, 'saved');
  });

  testWidgets('a refresh recovers a pushed route whose redirect failed', (
    WidgetTester tester,
  ) async {
    var fails = true;
    final router = GoRouter(
      errorBuilder: (_, _) => const Text('Error'),
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        GoRoute(
          path: '/form',
          redirect: (_, _) => fails ? throw GoException('failed') : null,
          builder: (_, _) => const Text('Form'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    String? result;
    unawaited(router.push<String>('/form').then((String? value) => result = value));
    await tester.pumpAndSettle();
    expect(find.text('Error'), findsOneWidget);

    fails = false;
    router.refresh();
    await tester.pumpAndSettle();
    expect(find.text('Form'), findsOneWidget);

    router.pop('saved');
    await tester.pumpAndSettle();
    expect(result, 'saved');
  });

  testWidgets('a refresh that onEnter blocks does not change a failed pushed route', (
    WidgetTester tester,
  ) async {
    var fails = true;
    var blocks = false;
    final router = GoRouter(
      onEnter: (_, _, _, _) => blocks ? const Block.stop() : const Allow(),
      errorBuilder: (_, _) => const Text('Error'),
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        GoRoute(
          path: '/form',
          redirect: (_, _) => fails ? throw GoException('failed') : null,
          builder: (_, _) => const Text('Form'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    unawaited(router.push('/form'));
    await tester.pumpAndSettle();
    expect(find.text('Error'), findsOneWidget);

    fails = false;
    blocks = true;
    router.refresh();
    await tester.pumpAndSettle();

    expect(find.text('Error'), findsOneWidget);
    expect(find.text('Form'), findsNothing);
  });

  testWidgets('onExit is not called on a refresh above a pushed location without a route', (
    WidgetTester tester,
  ) async {
    var exits = 0;
    final router = GoRouter(
      errorBuilder: (_, _) => const Text('Error'),
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        GoRoute(
          path: '/form',
          builder: (_, _) => const Text('Form'),
          onExit: (_, _) {
            exits++;
            return true;
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    String? errorResult;
    unawaited(router.push<String>('/missing').then((String? value) => errorResult = value));
    await tester.pumpAndSettle();
    String? result;
    unawaited(router.push<String>('/form').then((String? value) => result = value));
    await tester.pumpAndSettle();

    router.refresh();
    await tester.pumpAndSettle();
    expect(exits, 0);

    router.pop('saved');
    await tester.pumpAndSettle();
    expect(result, 'saved');
    expect(find.text('Error'), findsOneWidget);
    router.pop('closed');
    await tester.pumpAndSettle();
    expect(errorResult, 'closed');
  });

  testWidgets('a route closed while a refresh waits on an async onExit stays closed', (
    WidgetTester tester,
  ) async {
    final rootNavigatorKey = GlobalKey<NavigatorState>();
    final exitCompleter = Completer<bool>();
    var fails = true;
    final router = GoRouter(
      navigatorKey: rootNavigatorKey,
      errorBuilder: (_, _) => const Text('Error'),
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        GoRoute(
          path: '/failed',
          redirect: (_, _) => fails ? throw GoException('failed') : null,
          builder: (_, _) => const Text('Recovered'),
        ),
        GoRoute(
          path: '/guard',
          builder: (_, _) => const Text('Guard'),
          onExit: (_, _) => exitCompleter.future,
        ),
        GoRoute(path: '/form', builder: (_, _) => const Text('Form')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    for (final location in <String>['/failed', '/guard', '/form']) {
      unawaited(router.push(location));
      await tester.pumpAndSettle();
    }
    expect(find.text('Form'), findsOneWidget);

    // The recovered route differs from the error below /guard, so the refresh
    // asks /guard to exit.
    fails = false;
    router.refresh();
    await tester.pump();
    rootNavigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('Guard'), findsOneWidget);
    exitCompleter.complete(true);
    await tester.pumpAndSettle();

    expect(find.text('Form'), findsNothing);
    expect(find.text('Guard'), findsOneWidget);
  });

  testWidgets('a routing config change updates the error of a pushed route', (
    WidgetTester tester,
  ) async {
    final home = GoRoute(path: '/', builder: (_, _) => const Text('Home'));
    final routingConfig = ValueNotifier<RoutingConfig>(
      RoutingConfig(
        routes: <RouteBase>[
          home,
          GoRoute(
            path: '/form',
            redirect: (_, _) => throw GoException('failed'),
            builder: (_, _) => const Text('Form'),
          ),
        ],
      ),
    );
    addTearDown(routingConfig.dispose);
    final router = GoRouter.routingConfig(
      routingConfig: routingConfig,
      errorBuilder: (_, GoRouterState state) => Text(state.error!.message),
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    unawaited(router.push('/form'));
    await tester.pumpAndSettle();
    expect(find.text('failed'), findsOneWidget);

    routingConfig.value = RoutingConfig(routes: <RouteBase>[home]);
    await tester.pumpAndSettle();

    expect(find.text('no routes for location: /form'), findsOneWidget);
  });

  testWidgets('a refresh keeps a push that waits on an async redirect', (
    WidgetTester tester,
  ) async {
    Completer<String?>? redirectCompleter;
    final router = GoRouter(
      redirect: (_, _) => redirectCompleter?.future,
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        GoRoute(path: '/form', builder: (_, _) => const Text('Form')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();

    redirectCompleter = Completer<String?>();
    String? result;
    unawaited(router.push<String>('/form').then((String? value) => result = value));
    router.refresh();
    redirectCompleter.complete();
    await tester.pumpAndSettle();
    expect(find.text('Form'), findsOneWidget);

    router.pop('saved');
    await tester.pumpAndSettle();
    expect(result, 'saved');
  });

  testWidgets('a refresh keeps a browser navigation that waits on an async redirect', (
    WidgetTester tester,
  ) async {
    final List<Map<Object?, Object?>> navigationUpdates = _recordNavigationUpdates(tester);
    Completer<String?>? redirectCompleter;
    final router = GoRouter(
      redirect: (_, _) => redirectCompleter?.future,
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        GoRoute(path: '/form', builder: (_, _) => const Text('Form')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    final Map<Object?, Object?> homeEntry = navigationUpdates.last;
    unawaited(router.push('/form'));
    await tester.pumpAndSettle();

    redirectCompleter = Completer<String?>();
    unawaited(_reportBrowserNavigation(router, homeEntry));
    router.refresh();
    redirectCompleter.complete();
    await tester.pumpAndSettle();

    expect(find.text('Home'), findsOneWidget);
    expect(find.text('Form'), findsNothing);
  });

  testWidgets('onExit is not called on a refresh after a browser navigation', (
    WidgetTester tester,
  ) async {
    final List<Map<Object?, Object?>> navigationUpdates = _recordNavigationUpdates(tester);
    var exits = 0;
    final router = GoRouter(
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (_, _) => const Text('Home')),
        GoRoute(
          path: '/a',
          builder: (_, _) => const Text('A'),
          onExit: (_, _) {
            exits++;
            return true;
          },
        ),
        GoRoute(path: '/b', builder: (_, _) => const Text('B')),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    unawaited(router.push('/a'));
    await tester.pumpAndSettle();
    final Map<Object?, Object?> entry = navigationUpdates.last;
    unawaited(router.push('/b'));
    await tester.pumpAndSettle();
    await _reportBrowserNavigation(router, entry);
    await tester.pumpAndSettle();
    expect(find.text('A'), findsOneWidget);
    exits = 0;

    router.refresh();
    await tester.pumpAndSettle();

    expect(exits, 0);
  });
}

/// Records the history entries that the router reports to the browser.
List<Map<Object?, Object?>> _recordNavigationUpdates(WidgetTester tester) {
  final updates = <Map<Object?, Object?>>[];
  final TestDefaultBinaryMessenger messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.navigation, (MethodCall call) async {
    if (call.method == 'routeInformationUpdated') {
      updates.add(call.arguments as Map<Object?, Object?>);
    }
    return null;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.navigation, null));
  return updates;
}

/// Navigates to a recorded history entry, as browser back and forward do.
Future<bool> _reportBrowserNavigation(GoRouter router, Map<Object?, Object?> entry) {
  return router.routeInformationProvider.didPushRouteInformation(
    RouteInformation(uri: Uri.parse(entry['uri']! as String), state: entry['state']),
  );
}

void _testPushedExtraSurvivesRefresh(
  String description, {
  required Object Function() extraFactory,
  Codec<Object?, Object?>? extraCodec,
}) {
  testWidgets('$description survives a refreshListenable tick on a pushed route', (
    WidgetTester tester,
  ) async {
    var onExitCount = 0;
    final Object extra = extraFactory();
    final notifier = ValueNotifier<int>(0);
    addTearDown(notifier.dispose);
    final router = GoRouter(
      initialLocation: '/',
      extraCodec: extraCodec,
      refreshListenable: notifier,
      routes: <GoRoute>[
        GoRoute(path: '/', builder: (_, _) => const SizedBox.shrink()),
        GoRoute(
          path: '/form',
          builder: (_, _) => const SizedBox.shrink(),
          onExit: (_, _) {
            onExitCount++;
            return true;
          },
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));

    String? result;
    unawaited(router.push<String>('/form', extra: extra).then((String? value) => result = value));
    await tester.pumpAndSettle();
    expect(router.state.extra, same(extra));

    notifier.value++;
    await tester.pumpAndSettle();

    expect(onExitCount, 0);
    expect(router.state.extra, same(extra));

    router.pop<String>('saved');
    await tester.pumpAndSettle();
    expect(result, 'saved');
  });
}

class _IdentityExtra {
  _IdentityExtra(this.id);

  final int id;
}

class _IdentityExtraCodec extends Codec<Object?, Object?> {
  @override
  Converter<Object?, Object?> get decoder => const _IdentityExtraDecoder();

  @override
  Converter<Object?, Object?> get encoder => const _IdentityExtraEncoder();
}

class _IdentityExtraDecoder extends Converter<Object?, Object?> {
  const _IdentityExtraDecoder();

  @override
  Object? convert(Object? input) => input == null ? null : _IdentityExtra(input as int);
}

class _IdentityExtraEncoder extends Converter<Object?, Object?> {
  const _IdentityExtraEncoder();

  @override
  Object? convert(Object? input) => input == null ? null : (input as _IdentityExtra).id;
}

class _UnserializableExtra {
  _UnserializableExtra(this.id);

  final int id;
}
