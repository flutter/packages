// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

@TypedStatefulShellBranch<BranchWithWrongContainerObserversData>()
class BranchWithWrongContainerObserversData extends StatefulShellBranchData {
  const BranchWithWrongContainerObserversData();

  static const Set<NavigatorObserver> $observers = <NavigatorObserver>{};
}
