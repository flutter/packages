// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import 'types.dart';

/// Converts an (app-facing) [WebViewConfiguration] to a (platform interface)
/// [InAppWebViewConfiguration].
InAppWebViewConfiguration convertWebViewConfiguration(WebViewConfiguration config) {
  return InAppWebViewConfiguration(
    enableJavaScript: config.enableJavaScript,
    enableDomStorage: config.enableDomStorage,
    headers: config.headers,
  );
}

/// Converts an (app-facing) [BrowserConfiguration] to a (platform interface)
/// [InAppBrowserConfiguration].
InAppBrowserConfiguration convertBrowserConfiguration(BrowserConfiguration config) {
  return InAppBrowserConfiguration(showTitle: config.showTitle);
}

/// Converts an (app-facing) [ExternalApplicationConfiguration] to a (platform
/// interface) [ExternalAppConfiguration].
ExternalAppConfiguration convertExternalApplicationConfiguration(
  ExternalApplicationConfiguration config,
) {
  return ExternalAppConfiguration(launchInNewTask: config.launchInNewTask);
}

/// Converts an (app-facing) [LaunchMode] to a (platform interface)
/// [PreferredLaunchMode].
PreferredLaunchMode convertLaunchMode(LaunchMode mode) {
  switch (mode) {
    case LaunchMode.platformDefault:
      return PreferredLaunchMode.platformDefault;
    case LaunchMode.inAppBrowserView:
      return PreferredLaunchMode.inAppBrowserView;
    case LaunchMode.inAppWebView:
      return PreferredLaunchMode.inAppWebView;
    case LaunchMode.externalApplication:
      return PreferredLaunchMode.externalApplication;
    case LaunchMode.externalNonBrowserApplication:
      return PreferredLaunchMode.externalNonBrowserApplication;
  }
}
