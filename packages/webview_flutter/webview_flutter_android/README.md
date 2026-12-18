# webview\_flutter\_android

The Android implementation of [`webview_flutter`][1].

## Usage

This package is [endorsed][2], which means you can simply use `webview_flutter`
normally. This package will be automatically included in your app when you do,
so you do not need to add it to your `pubspec.yaml`.

However, if you `import` this package to use any of its APIs directly, you
should add it to your `pubspec.yaml` as usual.

## Display Mode

This plugin supports two different platform view display modes. The default display mode is subject
to change in the future, and will not be considered a breaking change, so if you want to ensure a
specific mode, you can set it explicitly.

### Texture Layer Hybrid Composition

This is the current default mode, and is the display mode used by most
plugins starting with Flutter 3.0. This is more performant than Hybrid Composition, but has some
limitations from using an Android [SurfaceTexture](https://developer.android.com/reference/android/graphics/SurfaceTexture).
See:
* https://github.com/flutter/flutter/issues/104889
* https://github.com/flutter/flutter/issues/116954

### Hybrid Composition

This ensures that the WebView will display and work as expected in the edge cases noted above, at
the cost of some performance. See:
* https://docs.flutter.dev/platform-integration/android/platform-views#performance

This can be configured with
`AndroidWebViewWidgetCreationParams.displayWithHybridComposition`. See https://pub.dev/packages/webview_flutter#platform-specific-features
for more details on setting platform-specific features in the main plugin.

## External Native API

The plugin also provides a native API accessible by the native code of Android applications or
packages. This API follows the convention of breaking changes of the Dart API, which means that any
changes to the class that are not backwards compatible will only be made with a major version change
of the plugin. Native code other than this external API does not follow breaking change conventions,
so app or plugin clients should not use any other native APIs.

The API can be accessed by importing the native class `WebViewFlutterAndroidExternalApi`:

Java:

```java
import io.flutter.plugins.webviewflutter.WebViewFlutterAndroidExternalApi;
```

## Enable Payment Request in WebView

The Payment Request API can be enabled by calling `AndroidWebViewController.setPaymentRequestEnabled` after
checking `AndroidWebViewController.isWebViewFeatureSupported`.

<?code-excerpt "example/lib/readme_excerpts.dart (payment_request_example)"?>
```dart
final bool paymentRequestEnabled = await androidController.isWebViewFeatureSupported(
  WebViewFeatureType.paymentRequest,
);

if (paymentRequestEnabled) {
  await androidController.setPaymentRequestEnabled(true);
}
```

Add intent filters to your AndroidManifest.xml to discover and invoke Android payment apps using system intents:

```xml
<queries>
  <intent>
    <action android:name="org.chromium.intent.action.PAY"/>
  </intent>
  <intent>
    <action android:name="org.chromium.intent.action.IS_READY_TO_PAY"/>
  </intent>
  <intent>
    <action android:name="org.chromium.intent.action.UPDATE_PAYMENT_DETAILS"/>
  </intent>
</queries>
```

## Enable Web Authentication in WebView

WebAuthentication (WebAuthn) can be configured by calling
`AndroidWebViewController.setWebAuthenticationSupport` after checking
`AndroidWebViewController.isWebViewFeatureSupported`.

The WebAuthentication support level can be set to one of three values:
- **[WebAuthenticationSupport.none]**: Disables all WebAuthn requests
- **[WebAuthenticationSupport.forApp]**: Allows WebAuthn for the embedded application (default)
- **[WebAuthenticationSupport.forBrowser]**: Allows WebAuthn for any website (browser-like behavior)

<?code-excerpt "example/lib/readme_excerpts.dart (web_authentication_example)"?>
```dart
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
```

## Selecting files for upload

To handle HTML `<input type="file">` elements, add
[`file_selector`](https://pub.dev/packages/file_selector) to your app and import
`package:file_selector/file_selector.dart`. It uses `file_selector_android` on Android.

Call `enableFileSelection` with your `AndroidWebViewController` before loading
the page. The callback returns a file URI for each selected file, or an empty
list if the user cancels or the picker fails. You can report the failure to
the user in the catch block before returning the empty list.

This example opens existing files, including for
inputs with the `multiple` attribute. It does not capture new media or save files.

<?code-excerpt "example/lib/readme_excerpts.dart (file_selector_example)"?>
```dart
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
```

## Fullscreen Video

To display a video as fullscreen, an app must manually handle the notification that the current page
has entered fullscreen mode. This can be done by calling
`AndroidWebViewController.setCustomWidgetCallbacks`. Below is an example implementation.

<?code-excerpt "example/lib/main.dart (fullscreen_example)"?>
```dart
androidController.setCustomWidgetCallbacks(
  onShowCustomWidget: (Widget widget, OnHideCustomWidgetCallback callback) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) => widget,
        fullscreenDialog: true,
      ),
    );
  },
  onHideCustomWidget: () {
    Navigator.of(context).pop();
  },
);
```

## Geolocation

By default, WebView does not allow geolocation requests. To allow them, call
`setGeolocationPermissionsPromptCallbacks` on the `AndroidWebViewController` to
configure a prompt handler. For example, to unconditionally allow all requests:

<?code-excerpt "example/lib/readme_excerpts.dart (geolocation_example)"?>
```dart
await androidController.setGeolocationPermissionsPromptCallbacks(
  onShowPrompt: (GeolocationPermissionsRequestParams request) async {
    return const GeolocationPermissionsResponse(allow: true, retain: true);
  },
);
```

**Important:** Geolocation requests should only be allowed unconditionally if
the web view content is restricted to domains you control or trust. If you are
showing untrusted content, the `onShowPrompt` implementation should request
permission from the user before responding.

Your application must have geolocation permissions granted in order for the
WebView to have access to geolocation.

## Contributing

For information on contributing to this plugin, see [`CONTRIBUTING.md`](CONTRIBUTING.md).

[1]: https://pub.dev/packages/webview_flutter
[2]: https://flutter.dev/to/endorsed-federated-plugin
