// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter_test/flutter_test.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

void main() {
  test('LaunchOptions have default InAppBrowserConfiguration when not passed', () {
    expect(const LaunchOptions().browserConfiguration, const InAppBrowserConfiguration());
  });

  test('passing non-default InAppBrowserConfiguration to LaunchOptions works', () {
    const browserConfiguration = InAppBrowserConfiguration(showTitle: true);

    const launchOptions = LaunchOptions(browserConfiguration: browserConfiguration);

    expect(launchOptions.browserConfiguration, browserConfiguration);
  });

  test('LaunchOptions have default ExternalAppConfiguration when not passed', () {
    expect(const LaunchOptions().externalAppConfiguration, const ExternalAppConfiguration());
  });

  test('passing non-default ExternalAppConfiguration to LaunchOptions works', () {
    const externalAppConfiguration = ExternalAppConfiguration(launchInNewTask: true);

    const launchOptions = LaunchOptions(externalAppConfiguration: externalAppConfiguration);

    expect(launchOptions.externalAppConfiguration, externalAppConfiguration);
  });
}
