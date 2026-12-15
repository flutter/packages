// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:pigeon/pigeon.dart';

// Reuses the other fixture's API name to exercise symbol isolation when both
// generated translation units are linked into the same library.
@HostApi()
abstract class CppTestApi {
  int add(int value);
}
