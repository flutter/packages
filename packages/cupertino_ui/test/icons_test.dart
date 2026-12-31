// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Cupertino chevron aliases mirror in right-to-left layouts', () {
    expect(CupertinoIcons.chevron_back.matchTextDirection, isTrue);
    expect(CupertinoIcons.chevron_forward.matchTextDirection, isTrue);
    expect(CupertinoIcons.chevron_left.matchTextDirection, isTrue);
    expect(CupertinoIcons.chevron_right.matchTextDirection, isTrue);
  });
}
