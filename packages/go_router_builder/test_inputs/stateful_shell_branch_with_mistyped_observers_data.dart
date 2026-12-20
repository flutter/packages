// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:go_router/go_router.dart';

@TypedStatefulShellBranch<StatefulShellBranchWithMistypedObserversData>()
class StatefulShellBranchWithMistypedObserversData
    extends StatefulShellBranchData {
  const StatefulShellBranchWithMistypedObserversData();

  static const String $initialLocation = '/main/second-tab';

  // Mistyped on purpose: not List<NavigatorObserver>, so the builder must
  // ignore this field instead of generating invalid code.
  static const List<String> $observers = <String>[];
}
