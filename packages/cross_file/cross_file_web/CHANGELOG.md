## 1.2.0

* Adds implementation for `PlatformScopedStorageXFile.canWrite` that always returns false.

## 1.1.1

* Detaches the Finalizer callback when a blob-backed `PlatformScopedStorageXFile` (created via
  `WebScopedStorageXFileCreationParams.fromBlob` or `WebScopedStorageXFileCreationParams.fromBytes`)
  is disposed manually, preventing `URL.revokeObjectURL` from being called again upon garbage
  collection.
* Updates minimum supported SDK version to Flutter 3.44/Dart 3.12.

## 1.1.0

* Adds a library that can be compiled when imported on non-web platforms. Includes
  cross-platform safe references to `WebScopedStorageXFileCreationParams`,
  `WebScopedStorageXFileExtension`, and `CrossFileWeb`. Add the following import to use:
  `import 'package:cross_file_web/cross_file_web_safe.dart`.
* Adds support to create creation params from a `Uint8List`. See
  `WebScopedStorageXFileCreationParams.fromBytes`.
* Updates minimum supported SDK version to Flutter 3.41/Dart 3.11.

## 1.0.0

* Initial release.
