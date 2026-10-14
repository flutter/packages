## 6.5.0

* Uses the `nonce` from `AuthenticateParameters`, when provided, instead of
  the nonce passed to `init`.

## 6.4.1

* Adds App Check setup instructions to the README.

## 6.4.0

* Adds support for `GoogleSignIn` 10.x.
* Updates minimum supported SDK version to Flutter 3.47/Dart 3.13.
* Updates minimum iOS version to 15 and minimum macOS version to 12.

## 6.3.9

* Converts the iOS example app and UI tests to Swift.

## 6.3.8

* Removes the public iOS `handleOpen` helper. On macOS `handleOpen` remains public because it implements `FlutterAppLifecycleDelegate`.

## 6.3.7

* Converts the plugin to Swift-only by removing the Objective-C exception catcher. SDK configuration failures now crash natively instead of being reported as Dart errors.

## 6.3.6

* Converts the Pigeon host API from Objective-C to Swift.
* Updates minimum supported SDK version to Flutter 3.41/Dart 3.11.

## 6.3.5

* Migrates ViewProvider and GID SDK wrappers from Objective-C to Swift.
* Returns an error when no host view is available to present Google Sign-In.

## 6.3.4

* Migrates the plugin class from Objective-C to Swift.
* Adds a CocoaPods placeholder header so the generated Swift header can import `google_sign_in_ios.h`.
* Fixes scene URL handling to report whether Google Sign-In handled the URL.
* Returns an error when Google Sign-In reports a user without a user ID.

## 6.3.3

* Creates Swift Package Manager target for Swift implementation.

## 6.3.2

* Updates pigeon dev_dependency to ^27.3.2 for analyzer 14 compatibility.

## 6.3.1

* Improves testability of iOS scene URL handling.

## 6.3.0

* Adds UIScene compatibility.
* Updates minimum supported SDK version to Flutter 3.38/Dart 3.10.
## 6.2.5

* Updates native header visibility for Swift testing.

## 6.2.4

* Updates to Pigeon 26.

## 6.2.3

* Internal restructuring to improve testability.

## 6.2.2

* Updates minimum supported version to iOS 13.
* Updates minimum supported SDK version to Flutter 3.35/Dart 3.9.

## 6.2.1

* Fixes a bug that would cause `serverAuthorizationTokensForScopes` to
  return null even when called for a user that had just authenticated.

## 6.2.0

* Adds support for the `clearAuthorizationToken` method.
* Updates minimum supported SDK version to Flutter 3.29/Dart 3.7.

## 6.1.0

* Updates to `GoogleSignIn` 9.0.
* Adds support for the `nonce` parameter.

## 6.0.1

* Returns configuration errors as `PlatformException`s in Dart instead of
  crashing the app.

## 6.0.0

* **BREAKING CHANGE**: Switches to implementing version 3.0 of the platform
  interface package, rather than 2.x, significantly changing the API surface.
* Updates minimum supported SDK version to Flutter 3.27/Dart 3.6.

## 5.9.0

* Updates Google Sign-In SDK to 8.0+.

## 5.8.1

* Asserts that new `forceAccountName` parameter is null (not used in iOS).

## 5.8.0

* Updates minimum supported SDK version to Flutter 3.22/Dart 3.4.
* Adds Swift Package Manager compatibility.

## 5.7.8

* Updates Pigeon for non-nullable collection type support.

## 5.7.7

* Fixes "callee requires a non-null parameter" analyzer warning.
* Updates minimum supported SDK version to Flutter 3.19/Dart 3.3.

## 5.7.6

* Upgrades GoogleSignIn iOS SDK to 7.1.

## 5.7.5

* Pins GoogleSignIn to iOS SDK "7.0.0" while preparing the update to 7.1.

## 5.7.4

* Improves type handling in Objective-C code.
* Updates minimum iOS version to 12.0 and minimum Flutter version to 3.16.6.

## 5.7.3

* Adds privacy manifest.

## 5.7.2

* Updates `clearAuthCache` override to match base class declaration.

## 5.7.1

* Changes `pigeon` to a dev dependency.

## 5.7.0

* Adds support for macOS.
* Updates minimum supported SDK version to Flutter 3.16/Dart 3.2.

## 5.6.5

* Upgrades GoogleSignIn iOS SDK to 7.0.

## 5.6.4

* Converts platform communication to Pigeon.

## 5.6.3

* Adds pub topics to package metadata.
* Updates minimum supported SDK version to Flutter 3.7/Dart 2.19.

## 5.6.2

* Updates functions without a prototype to avoid deprecation warning.

## 5.6.1

* Clarifies explanation of endorsement in README.
* Aligns Dart and Flutter SDK constraints.

## 5.6.0

* Updates minimum Flutter version to 3.3 and iOS 11.

## 5.5.2

* Updates links for the merge of flutter/plugins into flutter/packages.
* Updates minimum Flutter version to 3.0.

## 5.5.1

* Fixes passing `serverClientId` via the channelled `init` call
* Updates minimum Flutter version to 2.10.

## 5.5.0

* Adds override for `GoogleSignInPlatform.initWithParams`.

## 5.4.0

* Adds support for `serverClientId` configuration option.
* Makes `Google-Services.info` file optional.

## 5.3.1

* Suppresses warnings for pre-iOS-13 codepaths.

## 5.3.0

* Supports arm64 iOS simulators by increasing GoogleSignIn dependency to version 6.2.

## 5.2.7

* Fixes library_private_types_in_public_api, sort_child_properties_last and use_key_in_widget_constructors
  lint warnings.

## 5.2.6

* Switches to an internal method channel, rather than the default.

## 5.2.5

* Splits from `google_sign_in` as a federated implementation.
