## 2.19.2

* Explicitly ignores errors from Dart callback tasks on iOS, and stops those tasks from keeping the map controller alive after it is disposed.

## 2.19.1

* Updates README to reflect that this is now the default endorsed iOS implementation.
* Updates minimum supported SDK version to Flutter 3.44/Dart 3.12.

## 2.19.0

* Adds support for tapping points of interest on the map.
* Updates minimum supported SDK version to Flutter 3.41/Dart 3.11.

## 2.18.14

* Adopts new Pigeon async Swift support.

## 2.18.13

* Converts remaining Objective-C code to Swift.

## 2.18.12

* Converts heatmap controller and data conversion to Swift.

## 2.18.11

* Converts marker controllers to Swift.

## 2.18.10

* Updates pigeon dev_dependency to ^27.3.2 for analyzer 14 compatibility.

## 2.18.9

* Converts overlay controllers to Swift.

## 2.18.8

* Converts circle, polygon, and polyline controllers to Swift.

## 2.18.7

* Converts parts of the implementation to Swift.

## 2.18.6

* Fixes a potential compilation issue in tile downscaling.

## 2.18.5

* Corrects the README header.

## 2.18.4

* Updates README to include setup information.

## 2.18.3

* Remove privacy manifest entries duplicated from Google Maps SDK.

## 2.18.2

* Adds attribution ID for Google Maps SDK usage.

## 2.18.1

* Removes the requirement to use static builds with Swift Package Manager.

## 2.18.0

* Adds support for advanced markers.

## 2.17.5

* Adds UIScene compatibility.

## 2.17.4

* Standardizes Objective-C class names.

## 2.17.3

* Initial release, based on 2.17.3 of `google_maps_flutter_ios`.
