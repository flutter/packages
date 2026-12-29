## 1.3.0

* Adds support to modify files and directories. See `PlatformXFile.openWrite`,
  `PlatformXFile.writeAsString`, `PlatformXFile.delete`, `PlatformXDirectory.createFile`,
  `PlatformXDirectory.createDirectory`, `PlatformXDirectory.delete`,
  `PlatformScopedStorageXFile.canWrite`, and `PlatformScopedStorageXDirectory.canWrite`.
* Fixes `UnsupportedError`s in default implementations not sending error to returned `Future`.
* Updates documentation to more consistently use `resource` and `container`.

## 1.2.0

* Adds `PlatformXEntity.toFilePath` to provide a file path when supported by a platform
  implementation.

## 1.1.0

* Moves `dispose` to `PlatformXEntity` base class.
* Updates minimum supported SDK version to Flutter 3.44/Dart 3.12.

## 1.0.0

* Initial release.
