// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late _FakeBrowser browser;

  Future<GoRouter> createRouter(
    WidgetTester tester, {
    String initialLocation = '/',
    bool routerNeglect = false,
  }) async {
    browser = _FakeBrowser(tester, initialLocation);
    final router = GoRouter(
      initialLocation: initialLocation,
      routerNeglect: routerNeglect,
      routes: <RouteBase>[
        GoRoute(path: '/', builder: (_, _) => const Text('home')),
        GoRoute(path: '/screen2', builder: (_, _) => const Text('screen2')),
        GoRoute(path: '/screen3', builder: (_, _) => const Text('screen3')),
        GoRoute(
          path: '/parent',
          builder: (_, _) => const Text('parent'),
          routes: <RouteBase>[GoRoute(path: 'child', builder: (_, _) => const Text('child'))],
        ),
      ],
    );
    router.routeInformationProvider.debugUrlStrategy = browser;
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
    return router;
  }

  final pops = <String, void Function(WidgetTester, GoRouter)>{
    'GoRouter.pop': (_, GoRouter router) => router.pop(),
    'Navigator.pop': (WidgetTester tester, _) =>
        tester.state<NavigatorState>(find.byType(Navigator).last).pop(),
  };
  for (final MapEntry<String, void Function(WidgetTester, GoRouter)>(key: name, value: pop)
      in pops.entries) {
    // Regression test for https://github.com/flutter/flutter/issues/164969.
    testWidgets('browser back does not restore a route removed by $name', (
      WidgetTester tester,
    ) async {
      final GoRouter router = await createRouter(tester);
      router.push('/screen2');
      await tester.pumpAndSettle();
      router.push('/screen3');
      await tester.pumpAndSettle();
      expect(find.text('screen3'), findsOneWidget);

      pop(tester, router);
      await tester.pumpAndSettle();
      expect(find.text('screen2'), findsOneWidget);
      expect(browser.index, 1);

      await browser.userGoes(-1);
      expect(find.text('home'), findsOneWidget);
    });
  }

  testWidgets('pops in the same frame move the browser back once per route', (
    WidgetTester tester,
  ) async {
    final GoRouter router = await createRouter(tester);
    router.push('/screen2');
    await tester.pumpAndSettle();
    router.push('/screen3');
    await tester.pumpAndSettle();

    router.pop();
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(browser.index, 0);
    expect(browser.goCalls, <int>[-2]);
  });

  testWidgets('pops still complete the future of push', (WidgetTester tester) async {
    final GoRouter router = await createRouter(tester);
    final Future<String?> result = router.push<String>('/screen2');
    await tester.pumpAndSettle();
    router.push('/screen3');
    await tester.pumpAndSettle();

    router.pop();
    await tester.pumpAndSettle();
    router.pop('result');
    await tester.pumpAndSettle();
    expect(await result, 'result');
    expect(browser.index, 0);
  });

  testWidgets('navigation waits for the browser to arrive', (WidgetTester tester) async {
    final GoRouter router = await createRouter(tester);
    router.push('/screen2');
    await tester.pumpAndSettle();
    router.push('/screen3');
    await tester.pumpAndSettle();

    router.pop();
    await tester.pump();
    expect(browser.goCalls, <int>[-1]);
    expect(browser.index, 2);
    router.push('/parent');
    await tester.pump();
    expect(browser.index, 2);

    await tester.pumpAndSettle();
    expect(find.text('parent'), findsOneWidget);
    expect(browser.entries, hasLength(3));
    expect(browser.index, 2);

    await browser.userGoes(-1);
    expect(find.text('screen2'), findsOneWidget);
    await browser.userGoes(-1);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('pop moves back after the user pressed browser back', (WidgetTester tester) async {
    final GoRouter router = await createRouter(tester);
    router.push('/screen2');
    await tester.pumpAndSettle();
    router.push('/screen3');
    await tester.pumpAndSettle();
    await browser.userGoes(-1);
    expect(find.text('screen2'), findsOneWidget);

    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(browser.index, 0);
  });

  testWidgets('pop of a declarative sub-route opened with an extra moves back', (
    WidgetTester tester,
  ) async {
    final GoRouter router = await createRouter(tester);
    router.go('/parent');
    await tester.pumpAndSettle();
    router.go('/parent/child', extra: 'extra');
    await tester.pumpAndSettle();

    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('parent'), findsOneWidget);
    expect(browser.index, 1);
    expect(router.state.extra, 'extra');
    // The entry is updated to match what the router shows.
    expect(browser.entries[1].state.toString(), contains('extra'));

    await browser.userGoes(-1);
    expect(find.text('home'), findsOneWidget);
  });

  group('pop adds an entry', () {
    testWidgets('when there is no earlier entry', (WidgetTester tester) async {
      final GoRouter router = await createRouter(tester, initialLocation: '/parent/child');
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('parent'), findsOneWidget);
      expect(browser.goCalls, isEmpty);
      expect(browser.index, 1);
    });

    testWidgets('when the earlier entry shows other pages', (WidgetTester tester) async {
      final GoRouter router = await createRouter(tester);
      router.go('/parent/child');
      await tester.pumpAndSettle();
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('parent'), findsOneWidget);
      expect(browser.goCalls, isEmpty);
      expect(browser.index, 2);
    });

    testWidgets('when something else changed the browser history', (WidgetTester tester) async {
      final GoRouter router = await createRouter(tester);
      router.push('/screen2');
      await tester.pumpAndSettle();
      browser.pushState(null, '', '/other');
      router.pop();
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
      expect(browser.goCalls, isEmpty);
      expect(browser.index, 3);
    });

    testWidgets('when followed by a new navigation in the same frame', (WidgetTester tester) async {
      final GoRouter router = await createRouter(tester);
      router.push('/screen2');
      await tester.pumpAndSettle();
      router.pop();
      router.go('/');
      await tester.pumpAndSettle();
      expect(find.text('home'), findsOneWidget);
      expect(browser.goCalls, isEmpty);
      expect(browser.index, 2);
    });
  });

  testWidgets('pop does not move the browser when routerNeglect is true', (
    WidgetTester tester,
  ) async {
    final GoRouter router = await createRouter(tester, routerNeglect: true);
    router.push('/screen2');
    await tester.pumpAndSettle();
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
    expect(browser.goCalls, isEmpty);
    expect(browser.entries, hasLength(1));
  });
}

typedef _Entry = ({String url, Object? state});

/// Mimics the browser history together with how the web engine uses it.
class _FakeBrowser extends UrlStrategy {
  _FakeBrowser(this.tester, String initialUrl)
    : entries = <_Entry>[(url: initialUrl, state: null)] {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.navigation, (
      MethodCall call,
    ) async {
      if (call.method == 'routeInformationUpdated') {
        final arguments = call.arguments as Map<Object?, Object?>;
        final state = <String, Object?>{'serialCount': 0.0, 'state': arguments['state']};
        final url = arguments['uri']! as String;
        if (arguments['replace']! as bool) {
          replaceState(state, '', url);
        } else {
          pushState(state, '', url);
        }
      }
      return null;
    });
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.navigation,
        null,
      ),
    );
  }

  final WidgetTester tester;
  final List<_Entry> entries;
  final List<int> goCalls = <int>[];
  int index = 0;

  @override
  String getPath() => entries[index].url;

  @override
  Object? getState() => entries[index].state;

  @override
  String prepareExternalUrl(String internalUrl) => internalUrl;

  @override
  VoidCallback addPopStateListener(void Function(Object? state) fn) => () {};

  @override
  void pushState(Object? state, String title, String url) {
    entries
      ..removeRange(index + 1, entries.length)
      ..add((url: url, state: json.decode(json.encode(state))));
    index += 1;
  }

  @override
  void replaceState(Object? state, String title, String url) {
    entries[index] = (url: url, state: json.decode(json.encode(state)));
  }

  @override
  Future<void> go(int count) {
    goCalls.add(count);
    return _traverse(count);
  }

  /// Simulates the browser's back and forward buttons.
  Future<void> userGoes(int count) async {
    _traverse(count);
    await tester.pumpAndSettle();
  }

  Future<void> _traverse(int count) {
    // Browsers move through the history asynchronously.
    return Future<void>.delayed(const Duration(milliseconds: 10), () async {
      index += count;
      final Object? state = getState();
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        SystemChannels.navigation.name,
        SystemChannels.navigation.codec.encodeMethodCall(
          MethodCall('pushRouteInformation', <String, Object?>{
            'location': getPath(),
            'state': state is Map ? state['state'] : null,
          }),
        ),
        (_) {},
      );
    });
  }
}
