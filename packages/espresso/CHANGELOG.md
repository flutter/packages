## 0.4.0+27

* Bumps com.google.guava:guava from 33.6.0-android to 33.8.0-android.
* Updates minimum supported SDK version to Flutter 3.44/Dart 3.12.

## 0.4.0+26

* Adopts `code-excerpt` for the README's Dart driver snippet so it is
  validated against compilable, analyzed source, and updates it to use
  `integration_test`'s driver instead of the deprecated `flutter_driver`
  extension.
* Adopts `code-excerpt` for the README's `network_security_config.xml` and
  `build.gradle.kts` dependencies snippets.

## 0.4.0+25

* Bumps com.google.guava:guava from 33.5.0-android to 33.6.0-android.
* Updates minimum supported SDK version to Flutter 3.38/Dart 3.10.

## 0.4.0+24

* Updates build files from Groovy to Kotlin.

## 0.4.0+23

* Removed the unused `io.flutter.network-policy` metadata tag from the README and example application.

## 0.4.0+22

* Updates minimum supported SDK version to Flutter 3.35/Dart 3.9.
* Updates README to remove usesCleartextTraffic.  Users should use
  network security configuration instead. 

## 0.4.0+21

* Updates README to reflect currently supported OS version.
* Bumps `com.squareup.okhttp3:okhttp` from 5.3.1 to 5.3.2.

## 0.4.0+20

* Bumps com.android.tools.build:gradle from 8.12.1 to 8.13.1.

## 0.4.0+19

* Bumps `com.squareup.okhttp3:okhttp` from 5.3.0 to 5.3.1.

## 0.4.0+18

*  Bumps `com.squareup.okhttp3:okhttp` from 5.1.0 to 5.3.0.

## 0.4.0+17

* Resolves Gradle 9 deprecations.

## 0.4.0+16

* Bumps `com.google.guava:guava` from `33.4.8-android` to `33.5.0-android`.

## 0.4.0+15

* Updates Java compatibility version to 17.
* Updates minimum supported SDK version to Flutter 3.35/Dart 3.9.

## 0.4.0+14

* Bumps okhttp, junit, and truth dependencies.

## 0.4.0+13

* Bumps com.google.code.gson:gson from 2.11.0 to 2.13.2.

## 0.4.0+12

* Bumps androidx.test.espresso:espresso-* from 3.6.1 to 3.7.0.

## 0.4.0+11

* Bumps androidx.test.ext:truth from 1.6.0 to 1.7.0.

## 0.4.0+10

* Bumps com.android.tools.build:gradle to 8.12.1.

## 0.4.0+9

* Bumps `androidx.test:*` from 1.6.1 to 1.7.0.

## 0.4.0+8

* Bumps `com.google.guava:guava` from 33.3.1 to 33.4.8.
* Updates minimum supported SDK version to Flutter 3.29/Dart 3.7.

## 0.4.0+7

* Removes obsolete code related to supporting SDK <21.

## 0.4.0+6

* Updates compileSdk 34 to flutter.compileSdkVersion.

## 0.4.0+5

* Bumps com.squareup.okhttp3, com.google.code.gson, and com.google.truth.

## 0.4.0+4

* Updates agp to 8.7.2.

## 0.4.0+3

* Updates Java compatibility version to 11.
* Updates minimum supported SDK version to Flutter 3.24/Dart 3.5.

## 0.4.0+2

* Bumps `com.google.guava:guava` from `31.1` to `33.3.1`.

## 0.4.0+1

* Updates lint checks to ignore NewerVersionAvailable.

## 0.4.0

* Updates androidx.test.espresso version to 3.6.1.
* Updates androidx.test to 1.6.1.
* Removes androidx.test.annotation.ExperimentalTestApi.

## 0.3.0+10

* Removes additional references to v1 Android embedding.

## 0.3.0+9

* Updates minimum supported SDK version to Flutter 3.22/Dart 3.4.
* Removes support for apps using the v1 Android embedding.

## 0.3.0+8

* Updates minSdkVersion to 19.
* Updates minimum supported SDK version to Flutter 3.16/Dart 3.2.
* Updates compileSdk version to 34.

## 0.3.0+7

* Replaces call to deprecated `getObservatoryUri`.
* Updates minimum supported SDK version to Flutter 3.10/Dart 3.0.

## 0.3.0+6

* Adds pub topics to package metadata.
* Updates minimum supported SDK version to Flutter 3.7/Dart 2.19.

## 0.3.0+5

* Updates minimum supported SDK version to Flutter 3.3/Dart 2.18.
* Bumps okhttp version to 4.11.0.

## 0.3.0+4

* Fixes compatibility with AGP versions older than 4.2.

## 0.3.0+3

* Adds `targetCompatibilty` matching `sourceCompatibility` for older toolchains.

## 0.3.0+2

* Adds a namespace for compatibility with AGP 8.0.

## 0.3.0+1

* Sets an explicit Java compatibility version.

## 0.3.0

* **BREAKING CHANGE**: Migrates uses of the deprecated `@Beta` annotation to the new `@ExperimentalApi` annotation.
* Changes the severity of `javac` warnings so that they are treated as errors and fixes the violations.
* Aligns Dart and Flutter SDK constraints.

## 0.2.1

* Updates the version of com.google.truth:truth to 1.1.3.

## 0.2.0+10

* Updates espresso dependencies.
* Fixes example app to compile with multidex.
* Updates compileSdkVersion to 33.

## 0.2.0+9

* Updates links for the merge of flutter/plugins into flutter/packages.

## 0.2.0+8

* Updates espresso and junit dependencies.

## 0.2.0+7

* Updates espresso gradle and gson dependencies.
* Updates minimum Flutter version to 3.0.

## 0.2.0+6

* Updates espresso-accessibility to 3.5.1.
* Updates espresso-idling-resource to 3.5.1.

## 0.2.0+5

* Updates android gradle plugin to 7.3.1.

## 0.2.0+4

* Updates minimum Flutter version to 2.10.
* Bumps gson to 2.9.1

## 0.2.0+3

* Bumps okhttp to 4.10.0.

## 0.2.0+2

* Fixes library_private_types_in_public_api, sort_child_properties_last and use_key_in_widget_constructors
  lint warnings.

## 0.2.0+1

* Adds OS version support information to README.
* Updates `androidx.test.ext:junit` and `androidx.test.ext:truth` for
  compatibility with updated Flutter template.

## 0.2.0

* Updates compileSdkVersion to 31.
* **Breaking Change** Update guava version to latest stable: `com.google.guava:guava:31.1-android`.

## 0.1.0+4

* Updated Android lint settings.
* Updated package description.

## 0.1.0+3

* Remove references to the Android v1 embedding.

## 0.1.0+2

* Migrate maven repo from jcenter to mavenCentral

## 0.1.0+1

* Minor code cleanup
* Package metadata updates

## 0.1.0

* Update SDK requirement for null-safety compatibility.

## 0.0.1+9

* Update Flutter SDK constraint.

## 0.0.1+8

* Android: Handle deprecation & unchecked warning as error.

## 0.0.1+7

* Update android compileSdkVersion to 29.

## 0.0.1+6

* Keep handling deprecated Android v1 classes for backward compatibility.

## 0.0.1+5

* Replace deprecated `getFlutterEngine` call on Android.
* Fix CocoaPods podspec lint warnings.

## 0.0.1+4

* Remove Swift dependency.

## 0.0.1+3

* Make the pedantic dev_dependency explicit.

## 0.0.1+2

* Update te example app to avoid using deprecated api.

## 0.0.1+1

* Updates to README to avoid unnecessary imports and warnings.

## 0.0.1

* Initial open-source release of Espresso bindings for Flutter.
