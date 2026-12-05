// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

mixin HasInheritedOnExit on GoRouteData {
  @override
  FutureOr<bool> onExit(BuildContext context, GoRouterState state) => true;
}

mixin $HasInheritedOnExitRoute {}

@TypedGoRoute<HasInheritedOnExitRoute>(path: '/has-inherited-on-exit-route')
class HasInheritedOnExitRoute extends GoRouteData
    with $HasInheritedOnExitRoute, HasInheritedOnExit {}

abstract class OnExitBaseRoute extends GoRouteData {
  @override
  FutureOr<bool> onExit(BuildContext context, GoRouterState state) => true;
}

mixin $HasBaseInheritedOnExitRoute {}

@TypedGoRoute<HasBaseInheritedOnExitRoute>(path: '/has-base-inherited-on-exit-route')
class HasBaseInheritedOnExitRoute extends OnExitBaseRoute
    with $HasBaseInheritedOnExitRoute {}

mixin HasRelativeInheritedOnExit on RelativeGoRouteData {
  @override
  FutureOr<bool> onExit(BuildContext context, GoRouterState state) => true;
}

mixin $HasRelativeInheritedOnExitRoute {}

@TypedRelativeGoRoute<HasRelativeInheritedOnExitRoute>(
  path: 'has-relative-inherited-on-exit-route',
)
class HasRelativeInheritedOnExitRoute extends RelativeGoRouteData
    with $HasRelativeInheritedOnExitRoute, HasRelativeInheritedOnExit {}

abstract class RelativeOnExitBaseRoute extends RelativeGoRouteData {
  @override
  FutureOr<bool> onExit(BuildContext context, GoRouterState state) => true;
}

mixin $HasRelativeBaseInheritedOnExitRoute {}

@TypedRelativeGoRoute<HasRelativeBaseInheritedOnExitRoute>(
  path: 'has-relative-base-inherited-on-exit-route',
)
class HasRelativeBaseInheritedOnExitRoute extends RelativeOnExitBaseRoute
    with $HasRelativeBaseInheritedOnExitRoute {}

abstract class DocumentedBaseRoute extends GoRouteData {
  const DocumentedBaseRoute();

  /// Subclasses may override [onExit] to confirm navigation.
  @override
  FutureOr<bool> onExit(BuildContext context, GoRouterState state);
}

mixin $DocumentedOnExitRoute {}

@TypedGoRoute<DocumentedOnExitRoute>(path: '/documented-on-exit-route')
class DocumentedOnExitRoute extends DocumentedBaseRoute with $DocumentedOnExitRoute {}

mixin DocumentedOnExitMixin on GoRouteData {
  /// Subclasses may override [onExit] to confirm navigation.
  @override
  FutureOr<bool> onExit(BuildContext context, GoRouterState state);
}

mixin $DocumentedOnExitMixinRoute {}

@TypedGoRoute<DocumentedOnExitMixinRoute>(path: '/documented-on-exit-mixin-route')
class DocumentedOnExitMixinRoute extends GoRouteData
    with $DocumentedOnExitMixinRoute, DocumentedOnExitMixin {}

mixin AnalyticsMixin {
  static void onExit(String screen) {}
}

mixin $TrackedRoute {}

@TypedGoRoute<TrackedRoute>(path: '/tracked-route')
class TrackedRoute extends GoRouteData with $TrackedRoute, AnalyticsMixin {}
