// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// ignore_for_file: public_member_api_docs, unreachable_from_main

import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

part 'extra_example.g.dart';

void main() => runApp(const App());

final GoRouter _router = GoRouter(
  routes: $appRoutes,
  initialLocation: '/splash',
);

class App extends StatelessWidget {
  const App({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp.router(routerConfig: _router);
  }
}

class Extra {
  const Extra(this.value);

  final int value;
}

@TypedGoRoute<RequiredExtraRoute>(path: '/requiredExtra')
class RequiredExtraRoute extends GoRouteData with $RequiredExtraRoute {
  const RequiredExtraRoute({required this.$extra});

  final Extra $extra;

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      RequiredExtraScreen(extra: $extra);
}

class RequiredExtraScreen extends StatelessWidget {
  const RequiredExtraScreen({super.key, required this.extra});

  final Extra extra;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Required Extra')),
      body: Center(child: Text('Extra: ${extra.value}')),
    );
  }
}

@TypedGoRoute<OptionalExtraRoute>(
  path: '/optionalExtra',
  routes: <TypedGoRoute<GoRouteData>>[
    TypedGoRoute<ChildExtraRoute>(path: 'child'),
  ],
)
class OptionalExtraRoute extends GoRouteData with $OptionalExtraRoute {
  const OptionalExtraRoute({this.$extra});

  final Extra? $extra;

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      OptionalExtraScreen(extra: $extra);
}

class OptionalExtraScreen extends StatelessWidget {
  const OptionalExtraScreen({super.key, this.extra});

  final Extra? extra;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Optional Extra')),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Text('Extra: ${extra?.value}'),
            ElevatedButton(
              onPressed: () =>
                  const ChildExtraRoute($extra: ChildExtra('go')).go(context),
              child: const Text('Go to child'),
            ),
            ElevatedButton(
              onPressed: () =>
                  const ChildExtraRoute($extra: ChildExtra('push'))
                      .push<void>(context),
              child: const Text('Push child'),
            ),
          ],
        ),
      ),
    );
  }
}

class ChildExtra {
  const ChildExtra(this.value);

  final String value;
}

/// A sub-route whose `$extra` has a different type than its parent's.
class ChildExtraRoute extends GoRouteData with $ChildExtraRoute {
  const ChildExtraRoute({required this.$extra});

  final ChildExtra $extra;

  @override
  Widget build(BuildContext context, GoRouterState state) =>
      ChildExtraScreen(extra: $extra);
}

class ChildExtraScreen extends StatelessWidget {
  const ChildExtraScreen({super.key, required this.extra});

  final ChildExtra extra;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Child Extra')),
      body: Center(child: Text('Child extra: ${extra.value}')),
    );
  }
}

@TypedGoRoute<SplashRoute>(path: '/splash')
class SplashRoute extends GoRouteData with $SplashRoute {
  const SplashRoute();

  @override
  Widget build(BuildContext context, GoRouterState state) => const Splash();
}

class Splash extends StatelessWidget {
  const Splash({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Splash')),
      body: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          const Placeholder(),
          ElevatedButton(
            onPressed: () =>
                const RequiredExtraRoute($extra: Extra(1)).go(context),
            child: const Text('Required Extra'),
          ),
          ElevatedButton(
            onPressed: () =>
                const OptionalExtraRoute($extra: Extra(2)).go(context),
            child: const Text('Optional Extra'),
          ),
          ElevatedButton(
            onPressed: () => const OptionalExtraRoute().go(context),
            child: const Text('Optional Extra (null)'),
          ),
        ],
      ),
    );
  }
}
