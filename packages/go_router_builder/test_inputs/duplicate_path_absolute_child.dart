// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:go_router/go_router.dart';

mixin $ProfileRoute {}

mixin $RelativeSettingRoute {}

mixin $AbsoluteSettingRoute {}

// `setting` and `/setting` under `/profile` both match `/profile/setting`.
@TypedGoRoute<ProfileRoute>(
  path: '/profile',
  routes: <TypedRoute<RouteData>>[
    TypedGoRoute<RelativeSettingRoute>(path: 'setting'),
    TypedGoRoute<AbsoluteSettingRoute>(path: '/setting'),
  ],
)
class ProfileRoute extends GoRouteData with $ProfileRoute {
  const ProfileRoute();
}

class RelativeSettingRoute extends GoRouteData with $RelativeSettingRoute {
  const RelativeSettingRoute();
}

class AbsoluteSettingRoute extends GoRouteData with $AbsoluteSettingRoute {
  const AbsoluteSettingRoute();
}
