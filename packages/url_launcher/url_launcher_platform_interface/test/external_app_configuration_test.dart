// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

void main() {
  test('ExternalAppConfiguration defaults to launchInNewTask false', () {
    expect(const ExternalAppConfiguration().launchInNewTask, false);
  });

  test('ExternalAppConfiguration launchInNewTask can be set to true', () {
    expect(const ExternalAppConfiguration(launchInNewTask: true).launchInNewTask, true);
  });
}
