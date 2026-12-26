// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:file_selector/file_selector.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';
import 'package:webview_flutter_platform_interface/webview_flutter_platform_interface.dart';

/// Example function for README demonstration of Payment Request API.
Future<void> enablePaymentRequest() async {
  final controller = PlatformWebViewController(AndroidWebViewControllerCreationParams());
  final androidController = controller as AndroidWebViewController;
  // #docregion payment_request_example
  final bool paymentRequestEnabled = await androidController.isWebViewFeatureSupported(
    WebViewFeatureType.paymentRequest,
  );

  if (paymentRequestEnabled) {
    await androidController.setPaymentRequestEnabled(true);
  }
  // #enddocregion payment_request_example
}

/// Example function for README demonstration of Web Authentication support.
Future<void> enableWebAuthentication() async {
  final controller = PlatformWebViewController(AndroidWebViewControllerCreationParams());
  final androidController = controller as AndroidWebViewController;
  // #docregion web_authentication_example
  final bool webAuthenticationSupported = await androidController.isWebViewFeatureSupported(
    WebViewFeatureType.webAuthentication,
  );

  if (webAuthenticationSupported) {
    // Enable WebAuthn for the embedded app
    await androidController.setWebAuthenticationSupport(WebAuthenticationSupport.forApp);
    // Or for browser-like behavior supporting any website:
    // await androidController.setWebAuthenticationSupport(
    //   WebAuthenticationSupport.forBrowser,
    // );
  }
  // #enddocregion web_authentication_example
}

/// Example function for README demonstration of geolocation permissions for
/// a use case where the content is always trusted (for example, it only shows
/// content from a domain controlled by the app developer) and geolocation
/// should always be allowed.
Future<void> setGeolocationPermissionsPrompt() async {
  final controller = PlatformWebViewController(AndroidWebViewControllerCreationParams());
  final androidController = controller as AndroidWebViewController;
  // #docregion geolocation_example
  await androidController.setGeolocationPermissionsPromptCallbacks(
    onShowPrompt: (GeolocationPermissionsRequestParams request) async {
      return const GeolocationPermissionsResponse(allow: true, retain: true);
    },
  );
  // #enddocregion geolocation_example
}

// #docregion file_selector_example
/// Returns the selected file URIs, or an empty list if no files were selected.
Future<List<String>> selectFiles(FileSelectorParams params) async {
  final mimeTypes = <String>[];
  final extensions = <String>[];
  for (final String type in params.acceptTypes) {
    if (type.startsWith('.') && type.length > 1) {
      extensions.add(type.substring(1).toLowerCase());
    } else if (type.contains('/')) {
      mimeTypes.add(type);
    }
  }
  final types = <XTypeGroup>[
    if (mimeTypes.isNotEmpty || extensions.isNotEmpty)
      XTypeGroup(mimeTypes: mimeTypes, extensions: extensions),
  ];
  switch (params.mode) {
    case FileSelectorMode.open:
      final XFile? file = await openFile(acceptedTypeGroups: types);
      return <String>[if (file != null) Uri.file(file.path).toString()];
    case FileSelectorMode.openMultiple:
      final List<XFile> files = await openFiles(acceptedTypeGroups: types);
      return files.map((XFile file) => Uri.file(file.path).toString()).toList();
    case FileSelectorMode.save:
      return <String>[];
  }
}

/// Registers a file picker for HTML file inputs.
Future<void> enableFileSelection(AndroidWebViewController controller) async {
  await controller.setOnShowFileSelector((FileSelectorParams params) async {
    try {
      return await selectFiles(params);
    } on Exception {
      // Complete the WebView request even if the picker fails to read a file.
      return <String>[];
    }
  });
}
// #enddocregion file_selector_example
