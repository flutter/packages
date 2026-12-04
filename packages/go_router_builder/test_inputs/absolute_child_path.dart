// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:go_router/go_router.dart';

mixin $ProfileRoute {}

mixin $SettingRoute {}

mixin $DetailRoute {}

mixin $UserRoute {}

mixin $UserSettingRoute {}

mixin $RootRoute {}

mixin $HomeRoute {}

mixin $FirstRoute {}

mixin $FirstSettingRoute {}

mixin $SecondRoute {}

mixin $SecondSettingRoute {}

// A child path that starts with `/` is still nested under its parent at
// runtime, so its location must include the parent path, at every level.
@TypedGoRoute<ProfileRoute>(
  path: '/profile',
  routes: <TypedRoute<RouteData>>[
    TypedGoRoute<SettingRoute>(
      path: '/setting',
      routes: <TypedRoute<RouteData>>[TypedGoRoute<DetailRoute>(path: '/detail')],
    ),
  ],
)
class ProfileRoute extends GoRouteData with $ProfileRoute {
  const ProfileRoute();
}

class SettingRoute extends GoRouteData with $SettingRoute {
  const SettingRoute();
}

class DetailRoute extends GoRouteData with $DetailRoute {
  const DetailRoute();
}

// The parent's path parameters stay path parameters of the child.
@TypedGoRoute<UserRoute>(
  path: '/users/:userId',
  routes: <TypedRoute<RouteData>>[TypedGoRoute<UserSettingRoute>(path: '/settings/:settingId')],
)
class UserRoute extends GoRouteData with $UserRoute {
  const UserRoute({required this.userId});

  final String userId;
}

class UserSettingRoute extends GoRouteData with $UserSettingRoute {
  const UserSettingRoute({required this.userId, required this.settingId});

  final String userId;
  final String settingId;
}

// A child that starts with `/` under the root route.
@TypedGoRoute<RootRoute>(
  path: '/',
  routes: <TypedRoute<RouteData>>[TypedGoRoute<HomeRoute>(path: '/home')],
)
class RootRoute extends GoRouteData with $RootRoute {
  const RootRoute();
}

class HomeRoute extends GoRouteData with $HomeRoute {
  const HomeRoute();
}

// The same absolute child path under two different parents gives two
// different locations, so they are not duplicates.
@TypedGoRoute<FirstRoute>(
  path: '/first',
  routes: <TypedRoute<RouteData>>[TypedGoRoute<FirstSettingRoute>(path: '/setting')],
)
class FirstRoute extends GoRouteData with $FirstRoute {
  const FirstRoute();
}

class FirstSettingRoute extends GoRouteData with $FirstSettingRoute {
  const FirstSettingRoute();
}

@TypedGoRoute<SecondRoute>(
  path: '/second',
  routes: <TypedRoute<RouteData>>[TypedGoRoute<SecondSettingRoute>(path: '/setting')],
)
class SecondRoute extends GoRouteData with $SecondRoute {
  const SecondRoute();
}

class SecondSettingRoute extends GoRouteData with $SecondSettingRoute {
  const SecondSettingRoute();
}
