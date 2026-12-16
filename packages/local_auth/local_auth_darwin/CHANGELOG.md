## 3.0.0

* **BREAKING CHANGE:** Removes the deprecated, unused `cancelButton` fields in
  `IOSAuthMessages` and `MacOSAuthMessages`, as well as the deprecated
  `iOSCancelButton` and `macOSCancelButton` getters.
* Fixes `IOSAuthMessages.hashCode` and `MacOSAuthMessages.hashCode` to be
  consistent with `operator ==`.

## 2.2.0

* Removes `package:intl` dependency. The deprecated, unused `iOSCancelButton`
  and `macOSCancelButton` getters now return unlocalized English strings.
  Default system dialog buttons remain localized by iOS and macOS; pass
  `IOSAuthMessages` or `MacOSAuthMessages` to customize or hide the fallback
  button title (see
  [Dialog customization](https://pub.dev/packages/local_auth#dialog-customization)).
* Exports `MacOSAuthMessages` from `package:local_auth_darwin/local_auth_darwin.dart`.

## 2.1.0

* Deprecates unused `cancelButton` fields in `IOSAuthMessages` and
  `MacOSAuthMessages`, as well as `iOSCancelButton` and `macOSCancelButton`.
* Updates minimum supported SDK version to Flutter 3.44/Dart 3.12.

## 2.0.5

* Fixes Swift 6 concurrency analyzer errors from `@MainActor` lifecycle delegate methods.
* Updates minimum supported SDK version to Flutter 3.41/Dart 3.11.

## 2.0.4

* Updates pigeon dev_dependency to ^27.3.2 for analyzer 14 compatibility.
* Updates minimum supported SDK version to Flutter 3.38/Dart 3.10.

## 2.0.3

* Adds iOS setup instructions to README.

## 2.0.2

* Improves compatibility with UIScene.
* Updates minimum supported SDK version to Flutter 3.38/Dart 3.10.

## 2.0.1

* Updates to Pigeon 26.

## 2.0.0

* **BREAKING CHANGES:**
  * Switches to `LocalAuthException` for error reporting.
  * Removes support for `useErrorDialogs`.

## 1.6.1

* Removes code for versions of iOS older than 13.0.
* Updates minimum supported SDK version to Flutter 3.35.

## 1.6.0

*  Provides more specific error codes on iOS for authentication failures.
    * `LockedOut` is now returned for biometric lockout.
    * `UserCancelled` is now returned when the user cancels the prompt.
    * `UserFallback` is now returned when the user selects the fallback option.

## 1.5.0

* Converts implementation to Swift.
* Updates minimum supported SDK version to Flutter 3.27/Dart 3.6.

## 1.4.3

* Handles when biometry hardware is available but permissions have been denied for the app.
* Updates minimum supported SDK version to Flutter 3.22/Dart 3.4.

## 1.4.2

* Adds compatibility with `intl` 0.20.0.

## 1.4.1

* Updates to the current version of Pigeon.
* Updates minimum supported SDK version to Flutter 3.19/Dart 3.3.

## 1.4.0

* Adds macOS support.

## 1.3.1

* Adjusts implementation for improved testability, and removes use of OCMock.

## 1.3.0

* Adds Swift Package Manager compatibility.

## 1.2.2

* Adds compatibility with `intl` 0.19.0.

## 1.2.1

* Renames the Objective-C plugin classes to avoid runtime conflicts with
  `local_auth_ios` in apps that have transitive dependencies on both.

## 1.2.0

* Renames the package previously published as [`local_auth_ios`](https://pub.dev/packages/local_auth_ios)
