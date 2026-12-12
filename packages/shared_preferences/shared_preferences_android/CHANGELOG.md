## 2.5.6

* Removes the `package` attribute from the Android manifest to fix a build warning with newer Android Gradle Plugin versions.

## 2.5.5

* Updates Pigeon to 30.0.1 to support multi-engine registration and deregistration.
* Updates `jni` to `^1.1.1` and removes manual web conditional FFI export and R8 consumer rules workarounds.

## 2.5.4

* Fixes eager SharedPreferences fetch in `LegacySharedPreferencesPlugin` executing synchronous disk I/O on Android main thread during startup by deferring the fetch until first use.

## 2.5.3

* Fixes web compilation of apps that import `package:shared_preferences_android`, for example to use `SharedPreferencesAsyncAndroidOptions`.

## 2.5.2

* Fixes a `NoSuchMethodError` at startup in Android release builds by adding consumer R8 rules that keep the Kotlin classes looked up through JNI.

## 2.5.1

* Updates `androidx.datastore:datastore` to 1.2.1.

## 2.5.0

* Updates internal implementation to use Pigeon JNI.

## 2.4.29

* Updates Robolectric to 4.17 and adds the JVM arguments it requires for unit tests.
* Updates minimum supported SDK version to Flutter 3.41/Dart 3.11.

## 2.4.28

* Updates pigeon dev_dependency to ^27.3.2 for analyzer 14 compatibility.

## 2.4.27

* Converts legacy backend to Kotlin.

## 2.4.26

* Updates internal implementation to use Kotlin Pigeon.

## 2.4.25

* Bumps the test-dependencies group across 2 directories with 1 update.
* Updates minimum supported SDK version to Flutter 3.38/Dart 3.10.

## 2.4.24

* Migrates to Built-in Kotlin to support AGP 9.
* Updates minimum supported SDK version to Flutter 3.44/Dart 3.12.

## 2.4.23

* Fixes dartdoc comments that accidentally used HTML.

## 2.4.22

* Updates build files from Groovy to Kotlin.

## 2.4.21

* Reverts `androidx.datastore:datastore` to 1.1.7 due to a regression 16 KB
  page size support in 1.2.0.
* Updates minimum supported SDK version to Flutter 3.35/Dart 3.9.

## 2.4.20

* Bumps androidx.datastore:datastore from 1.1.7 to 1.2.0.

## 2.4.19

* Bumps kotlin_version to 2.3.0.

## 2.4.18

* Bumps kotlin_version to 2.2.21.

## 2.4.17

* Bumps com.android.tools.build:gradle from 8.12.1 to 8.13.1.

## 2.4.16

* Updates to Pigeon 26.
* Updates minimum supported SDK version to Flutter 3.32/Dart 3.8.

## 2.4.15

* Resolves Gradle 9 deprecations.

## 2.4.14

* Updates Java compatibility version to 17.
* Updates minimum supported SDK version to Flutter 3.35/Dart 3.9.

## 2.4.13

* Bumps androidx.datastore:datastore from 1.1.3 to 1.1.7.

## 2.4.12

* Bumps com.android.tools.build:gradle to 8.12.1 and kotlin_version to 2.2.10.
* Updates minimum supported SDK version to Flutter 3.29/Dart 3.7.

## 2.4.11

* Updates kotlin version to 2.2.0 to enable gradle 8.11 support.

## 2.4.10

* Removes obsolete code related to supporting SDK <21.

## 2.4.9

* Enables callers to use `getInt` to read preference of type `int` that was written to shared preferences by native code without passing though plugin code.

## 2.4.8

* Updates compileSdk 34 to flutter.compileSdkVersion.

## 2.4.7

* Updates datastore to 1.1.3.

## 2.4.6

* Ensures that platform messages on background queues are handled in order.

## 2.4.5

* Bumps gradle-plugin to 2.1.10.

## 2.4.4

* Restores the behavior of throwing a `TypeError` when calling `getStringList`
  on a value stored with `setString`.

## 2.4.3

* Migrates `List<String>` value encoding to JSON.

## 2.4.2

* Bumps gradle-plugin to 2.1.0.

## 2.4.1

* Bumps kotlin version to 1.9.10 androidx.datastore:datastore from 1.0.0 to 1.1.1.

## 2.4.0

* Adds `SharedPreferences` support within `SharedPreferencesAsyncAndroid` API.

## 2.3.4

* Restrict types when decoding preferences.

## 2.3.3

* Updates Java compatibility version to 11.
* Updates minimum supported SDK version to Flutter 3.24/Dart 3.5.

## 2.3.2

* Bumps `com.android.tools.build:gradle` from 7.2.2 to 8.5.1.

## 2.3.1

* Fixes `getStringList` returning immutable list.

## 2.3.0

* Adds new `SharedPreferencesAsyncAndroid` API.

## 2.2.4

* Updates lint checks to ignore NewerVersionAvailable.

## 2.2.3

* Updates minimum supported SDK version to Flutter 3.22/Dart 3.4.
* Removes support for apps using the v1 Android embedding.

## 2.2.2

* Updates minSdkVersion to 19.
* Updates minimum supported SDK version to Flutter 3.16/Dart 3.2.
* Updates compileSdk version to 34.
* Updates mockito to 5.2.0.

## 2.2.1

* Adds pub topics to package metadata.
* Updates minimum supported SDK version to Flutter 3.7/Dart 2.19.
* Deletes deprecated splash screen meta-data element.

## 2.2.0

* Adds `clearWithParameters` and `getAllWithParameters` methods.
* Updates minimum supported SDK version to Flutter 3.3/Dart 2.18.

## 2.1.4

* Fixes compatibility with AGP versions older than 4.2.

## 2.1.3

* Adds a namespace for compatibility with AGP 8.0.

## 2.1.2

* Sets the required Java compile version to 1.8 for new features used in 2.1.1.

## 2.1.1

* Updates minimum Flutter version to 3.0.
* Converts implementation to Pigeon.

## 2.1.0

* Adds `getAllWithPrefix` and `clearWithPrefix` methods.

## 2.0.17

* Clarifies explanation of endorsement in README.
* Aligns Dart and Flutter SDK constraints.
* Updates compileSdkVersion to 33.

## 2.0.16

* Updates links for the merge of flutter/plugins into flutter/packages.
* Updates minimum Flutter version to 3.0.

## 2.0.15

* Updates code for stricter lint checks.

## 2.0.14

* Fixes typo in `SharedPreferencesAndroid` docs.
* Updates code for `no_leading_underscores_for_local_identifiers` lint.

## 2.0.13

* Updates gradle to 7.2.2.
* Updates minimum Flutter version to 2.10.

## 2.0.12

* Fixes library_private_types_in_public_api, sort_child_properties_last and use_key_in_widget_constructors
  lint warnings.

## 2.0.11

* Switches to an in-package method channel implementation.

## 2.0.10

* Removes dependency on `meta`.

## 2.0.9

* Updates compileSdkVersion to 31.

## 2.0.8

* Split from `shared_preferences` as a federated implementation.
