// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

class MyObserver extends NavigatorObserver {}

@TypedStatefulShellBranch<BranchWithSubclassObserversData>()
class BranchWithSubclassObserversData extends StatefulShellBranchData {
  const BranchWithSubclassObserversData();

  static final List<MyObserver> $observers = <MyObserver>[];
}
