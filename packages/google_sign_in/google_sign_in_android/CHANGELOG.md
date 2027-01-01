## 7.2.21

* Fixes a `Reply already submitted` crash when Credential Manager delivers multiple callbacks for a single sign-in or sign-out request.

## 7.2.20

* Bumps com.google.android.gms:play-services-auth from 21.6.0 to 22.0.0.

## 7.2.19

* Renames keep.xml to google_sign_in_keep.xml to avoid collisions with app-level keep rules during resource shrinking.

## 7.2.18

* Converts Java implementation code to Kotlin.
* Updates minimum supported SDK version to Flutter 3.41/Dart 3.11.

## 7.2.17

* Updates pigeon dev_dependency to ^27.3.2 for analyzer 14 compatibility.

## 7.2.16

* Keeps default_web_client_id resource from being stripped by resource shrinkers.

## 7.2.15

* Fixes an `IllegalStateException` ("Reply already submitted") crash when an authorization activity
  result for `REQUEST_CODE_AUTHORIZE` is delivered more than once (for example after a configuration
  change or process death).

## 7.2.14

* Uses Google Identity APIs to extract the user ID from the ID token.

## 7.2.13

* Bumps com.google.android.gms:play-services-auth from 21.5.1 to 21.6.0.
* Updates minimum supported SDK version to Flutter 3.38/Dart 3.10.

## 7.2.12

* Migrates to Built-in Kotlin to support AGP 9.
* Updates minimum supported SDK version to Flutter 3.44/Dart 3.12.

## 7.2.11

* Bumps AndroidX Credentials to v1.6.0
* Bumps Play Services Auth to v21.5.1
* Bumps Android Identity GoogleID to v1.2.0

## 7.2.10

* Updates build files from Groovy to Kotlin.

## 7.2.9

* Simplifies internal code for Kotlin/Java interoperability.

## 7.2.8

* Bumps kotlin_version to 2.3.0.

## 7.2.7

* Bumps kotlin_version to 2.2.21.

## 7.2.6

* Bumps com.android.tools.build:gradle from 8.12.1 to 8.13.1.

## 7.2.5

* Updates to Pigeon 26.

## 7.2.4

* Improves README and fixes minor typos.

## 7.2.3

* Removed mockito-inline and updated to mockito-core 5.17.0.

## 7.2.2

* Updates Java compatibility version to 17 and minimum supported SDK version to Flutter 3.35/Dart 3.9.

## 7.2.1

* Resolves Gradle 9 deprecations.

## 7.2.0

* Adds support for `disconnect`.

## 7.1.0

* Adds support for the `clearAuthorizationToken` method.

## 7.0.5

* Adds support for `hostedDomain` when authenticating.

## 7.0.4

* Bumps com.android.tools.build:gradle to 8.12.1 and kotlin_version to 2.2.10.
* Updates minimum supported SDK version to Flutter 3.29/Dart 3.7.

## 7.0.3

* Updates kotlin version to 2.2.0 to enable gradle 8.11 support.
* Adds more details and troubleshooting for `serverClientId` configuration
  via Firebase.

## 7.0.2

* Adds a README note about potentially confusing error returns from
  `CredentialManager`.

## 7.0.1

* Passes an activity context when requesting credentials, fixing an issue that
  prevented signing in on some devices.

## 7.0.0

* **BREAKING CHANGE**: Switches to implementing version 3.0 of the platform
  interface package, rather than 2.x, significantly changing the API surface.
* Switches to Sign in with Google (`CredentialManager`) as the underlying
  SDK, removing usage of the deprecated Google Sign In for Android SDK.
* Updates minimum supported SDK version to Flutter 3.27/Dart 3.6.

## 6.2.1

* Removes obsolete code related to supporting SDK <21.

## 6.2.0

* Adds a sign-in field to allow clients to explicitly specify an account name.

## 6.1.36

* Updates compileSdk 34 to flutter.compileSdkVersion.

## 6.1.35

* Removes the dependency on the Guava library.

## 6.1.34

* Removes unnecessary native code.

## 6.1.33

* Updates Pigeon for non-nullable collection type support.

## 6.1.32

* Updates Java compatibility version to 11.
* Updates minimum supported SDK version to Flutter 3.24/Dart 3.5.

## 6.1.31

* Bumps `com.google.guava:guava` from `32.0.1` to `33.3.1`.

## 6.1.30

* Temporarily downgrades Guava from version 33.3.0 to 32.0.1 to fix an R8 related error.

## 6.1.29

* Updates Guava to version 33.3.0.

## 6.1.28

* Updates lint checks to ignore NewerVersionAvailable.

## 6.1.27

* Updates AGP version to 8.5.0.

## 6.1.26

* Removes additional references to the v1 Android embedding.

## 6.1.25

* Updates Guava to version 33.2.1.

## 6.1.24

* Updates minimum supported SDK version to Flutter 3.22/Dart 3.4.
* Removes support for apps using the v1 Android embedding.

## 6.1.23

* Updates minSdkVersion to 19.
* Updates minimum supported SDK version to Flutter 3.16/Dart 3.2.

## 6.1.22

* Updates minimum supported SDK version to Flutter 3.13/Dart 3.1.
* Updates compileSdk version to 34.
* Updates play-services-auth version to 21.0.0.

## 6.1.21

* Updates `clearAuthCache` override to match base class declaration.
* Updates minimum supported SDK version to Flutter 3.10/Dart 3.0.

## 6.1.20

* Updates play-services-auth version to 20.7.0.

## 6.1.19

* Adds pub topics to package metadata.
* Updates minimum supported SDK version to Flutter 3.7/Dart 2.19.

## 6.1.18

* Updates play-services-auth version to 20.6.0.

## 6.1.17

* Converts method channels to Pigeon.

## 6.1.16

* Updates Guava to version 32.0.1.

## 6.1.15

* Updates minimum supported SDK version to Flutter 3.3/Dart 2.18.
* Updates Guava to version 32.0.0.

## 6.1.14

* Fixes compatibility with AGP versions older than 4.2.

## 6.1.13

* Adds `targetCompatibilty` matching `sourceCompatibility` for older toolchains.

## 6.1.12

* Adds a namespace for compatibility with AGP 8.0.

## 6.1.11

* Fixes Java warnings.

## 6.1.10

* Sets an explicit Java compatibility version.

## 6.1.9

* Updates play-services-auth version to 20.5.0.

## 6.1.8

* Clarifies explanation of endorsement in README.
* Aligns Dart and Flutter SDK constraints.
* Updates compileSdkVersion to 33.

## 6.1.7

* Updates links for the merge of flutter/plugins into flutter/packages.

## 6.1.6

* Minor implementation cleanup
* Updates minimum Flutter version to 3.0.

## 6.1.5

* Updates play-services-auth version to 20.4.1.

## 6.1.4

* Rolls Guava to version 31.1.

## 6.1.3

* Updates play-services-auth version to 20.4.0.

## 6.1.2

* Fixes passing `serverClientId` via the channelled `init` call

## 6.1.1

* Corrects typos in plugin error logs and removes not actionable warnings.
* Updates minimum Flutter version to 2.10.
* Updates play-services-auth version to 20.3.0.

## 6.1.0

* Adds override for `GoogleSignIn.initWithParams` to handle new `forceCodeForRefreshToken` parameter.

## 6.0.1

* Updates gradle version to 7.2.1 on Android.

## 6.0.0

* Deprecates `clientId` and adds support for `serverClientId` instead.
  Historically `clientId` was interpreted as `serverClientId`, but only on Android. On
  other platforms it was interpreted as the OAuth `clientId` of the app. For backwards-compatibility
  `clientId` will still be used as a server client ID if `serverClientId` is not provided.
* **BREAKING CHANGES**:
  * Adds `serverClientId` parameter to `IDelegate.init` (Java).

## 5.2.8

* Suppresses `deprecation` warnings (for using Android V1 embedding).

## 5.2.7

* Fixes library_private_types_in_public_api, sort_child_properties_last and use_key_in_widget_constructors
  lint warnings.

## 5.2.6

* Switches to an internal method channel, rather than the default.

## 5.2.5

* Splits from `google_sign_in` as a federated implementation.
