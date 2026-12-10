// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:go_router/go_router.dart';

import 'shared/prefixed_types.dart' as p;

@TypedGoRoute<RootRoute>(
  path: '/',
  routes: <TypedRoute<RouteData>>[
    TypedShellRoute<p.PrefixedShellRoute>(
      routes: <TypedRoute<RouteData>>[TypedGoRoute<p.PrefixedChildRoute>(path: 'child')],
    ),
  ],
)
class RootRoute extends GoRouteData with $RootRoute {
  const RootRoute();
}

mixin $RootRoute on GoRouteData {}
