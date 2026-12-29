// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:go_router/src/match.dart';

import 'test_helpers.dart';

void main() {
  testWidgets('RouteMatchList toString prints the fullPath', (WidgetTester tester) async {
    final routes = <GoRoute>[
      GoRoute(
        path: '/page-0',
        builder: (BuildContext context, GoRouterState state) => const Placeholder(),
      ),
    ];

    final GoRouter router = await createRouter(routes, tester, initialLocation: '/page-0');

    final RouteMatchList matches = router.routerDelegate.currentConfiguration;
    expect(matches.toString(), contains('/page-0'));
  });

  test('RouteMatchList compares', () async {
    final route = GoRoute(
      path: '/page-0',
      builder: (BuildContext context, GoRouterState state) => const Placeholder(),
    );
    final params1 = <String, String>{};
    final List<RouteMatchBase> match1 = RouteMatchBase.match(
      route: route,
      uri: Uri.parse('/page-0'),
      rootNavigatorKey: GlobalKey<NavigatorState>(),
      pathParameters: params1,
    );

    final params2 = <String, String>{};
    final List<RouteMatchBase> match2 = RouteMatchBase.match(
      route: route,
      uri: Uri.parse('/page-0'),
      rootNavigatorKey: GlobalKey<NavigatorState>(),
      pathParameters: params2,
    );

    final matches1 = RouteMatchList(matches: match1, uri: Uri.parse(''), pathParameters: params1);

    final matches2 = RouteMatchList(matches: match2, uri: Uri.parse(''), pathParameters: params2);

    final matches3 = RouteMatchList(
      matches: match2,
      uri: Uri.parse('/page-0'),
      pathParameters: params2,
    );

    expect(matches1 == matches2, isTrue);
    expect(matches1 == matches3, isFalse);
  });

  test('RouteMatchList is encoded and decoded correctly', () {
    final RouteConfiguration configuration = createRouteConfiguration(
      routes: <GoRoute>[
        GoRoute(
          path: '/a',
          builder: (BuildContext context, GoRouterState state) => const Placeholder(),
        ),
        GoRoute(
          path: '/b',
          builder: (BuildContext context, GoRouterState state) => const Placeholder(),
        ),
      ],
      redirectLimit: 0,
      navigatorKey: GlobalKey<NavigatorState>(),
      topRedirect: (_, _) => null,
    );
    final codec = RouteMatchListCodec(configuration);

    final RouteMatchList list1 = configuration.findMatch(Uri.parse('/a'));
    final RouteMatchList list2 = configuration.findMatch(Uri.parse('/b'));
    list1.push(
      ImperativeRouteMatch(
        pageKey: const ValueKey<String>('/b-p0'),
        matches: list2,
        completer: Completer<Object?>(),
      ),
    );

    final Map<Object?, Object?> encoded = codec.encode(list1);
    final RouteMatchList decoded = codec.decode(encoded);

    expect(decoded, isNotNull);
    expect(decoded, equals(list1));
  });

  group('unnormalized locations', () {
    late RouteConfiguration configuration;
    late RouteMatchListCodec codec;

    setUp(() {
      configuration = createRouteConfiguration(
        routes: <GoRoute>[
          GoRoute(
            path: '/',
            builder: (BuildContext context, GoRouterState state) => const Placeholder(),
          ),
          GoRoute(
            path: '/a',
            builder: (BuildContext context, GoRouterState state) => const Placeholder(),
            routes: <GoRoute>[
              GoRoute(
                path: 'b',
                builder: (BuildContext context, GoRouterState state) => const Placeholder(),
              ),
            ],
          ),
        ],
        redirectLimit: 0,
        navigatorKey: GlobalKey<NavigatorState>(),
        topRedirect: (_, _) => null,
      );
      codec = RouteMatchListCodec(configuration);
    });

    test('are decoded normalized', () {
      final Map<Object?, Object?> encoded = codec.encode(configuration.findMatch(Uri.parse('/')));

      encoded['location'] = '';
      RouteMatchList decoded = codec.decode(encoded);
      expect(decoded.uri.path, '/');
      expect(decoded.matches.single.matchedLocation, '/');

      encoded['location'] = 'a';
      decoded = codec.decode(encoded);
      expect(decoded.uri.path, '/a');
      expect(decoded.matches.single.matchedLocation, '/a');
    });

    test('keep the query string and drop a trailing slash when decoded', () {
      final Map<Object?, Object?> encoded = codec.encode(configuration.findMatch(Uri.parse('/')));

      encoded['location'] = '/a/';
      RouteMatchList decoded = codec.decode(encoded);
      expect(decoded.isError, isFalse);
      expect(decoded.uri.toString(), '/a');
      expect(decoded.matches.single.matchedLocation, '/a');

      encoded['location'] = '?foo=bar';
      decoded = codec.decode(encoded);
      expect(decoded.isError, isFalse);
      expect(decoded.uri.toString(), '/?foo=bar');
      expect(decoded.uri.queryParameters, <String, String>{'foo': 'bar'});
      expect(decoded.matches.single.matchedLocation, '/');

      encoded['location'] = 'a/?foo=bar';
      decoded = codec.decode(encoded);
      expect(decoded.isError, isFalse);
      expect(decoded.uri.toString(), '/a?foo=bar');
      expect(decoded.matches.single.matchedLocation, '/a');
    });

    test('in pushed routes are decoded normalized', () {
      final RouteMatchList list = configuration
          .findMatch(Uri.parse('/'))
          .push(
            ImperativeRouteMatch(
              pageKey: const ValueKey<String>('/a-p0'),
              matches: configuration.findMatch(Uri.parse('/a')),
              completer: Completer<Object?>(),
            ),
          );
      final Map<Object?, Object?> encoded = codec.encode(list);
      final imperativeMatches = encoded['imperativeMatches']! as List<Object?>;
      final pushed = imperativeMatches.single! as Map<Object?, Object?>;

      encoded['location'] = '';
      pushed['location'] = 'a/b/';
      final RouteMatchList decoded = codec.decode(encoded);

      expect(decoded.uri.path, '/');
      expect(decoded.matches, hasLength(2));
      final imperativeMatch = decoded.matches.last as ImperativeRouteMatch;
      expect(imperativeMatch.matches.isError, isFalse);
      expect(imperativeMatch.matches.uri.path, '/a/b');
      expect(imperativeMatch.matches.matches.map((RouteMatchBase m) => m.matchedLocation), <String>[
        '/a',
        '/a/b',
      ]);
    });

    test('are normalized by findMatch', () {
      expect(configuration.findMatch(Uri()).uri.path, '/');
      expect(configuration.findMatch(Uri.parse('a')).uri.path, '/a');
      expect(configuration.findMatch(Uri.parse('/a/b/')).uri.path, '/a/b');
      expect(configuration.findMatch(Uri.parse('/a/b/')).isError, isFalse);
    });

    test('reparse of an empty RouteMatchList does not throw', () {
      final RouteMatchList reparsed = configuration.reparse(RouteMatchList.empty);
      expect(reparsed.isError, isFalse);
      expect(reparsed.uri.path, '/');
      expect(reparsed.matches.single.matchedLocation, '/');
    });

    test('with repeated slashes are not matched', () {
      final RouteMatchList result = configuration.findMatch(Uri.parse('/a//b'));
      expect(result.isError, isTrue);
    });

    test('with a trailing slash passed straight to RouteMatchBase.match are not matched', () {
      // findMatch normalizes, so call the public matcher directly with a path
      // that leaves nothing for the child routes to match.
      final a = configuration.routes[1] as GoRoute;
      expect(
        RouteMatchBase.match(
          route: a,
          pathParameters: <String, String>{},
          rootNavigatorKey: configuration.navigatorKey,
          uri: Uri(path: '/a/'),
        ),
        isEmpty,
      );
    });
  });
}
