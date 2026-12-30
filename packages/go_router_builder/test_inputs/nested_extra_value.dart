// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:go_router/go_router.dart';

mixin $ParentExtraRoute {}

mixin $ChildExtraRoute {}

class ParentExtra {
  const ParentExtra();
}

class ChildExtra {
  const ChildExtra();
}

@TypedGoRoute<ParentExtraRoute>(
  path: '/parent',
  routes: <TypedRoute<RouteData>>[TypedGoRoute<ChildExtraRoute>(path: 'child')],
)
class ParentExtraRoute extends GoRouteData with $ParentExtraRoute {
  const ParentExtraRoute({this.$extra});
  final ParentExtra? $extra;
}

class ChildExtraRoute extends GoRouteData with $ChildExtraRoute {
  const ChildExtraRoute({required this.$extra});
  final ChildExtra $extra;
}
