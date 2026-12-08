## 1.1.0

* Adds support to modify files and directories. See `PlatformXFile.openWrite`,
  `PlatformXFile.writeAsString`, `PlatformXFile.delete`, `PlatformXDirectory.createFile`,
  `PlatformXDirectory.createDirectory`, `PlatformXDirectory.delete`,
  `PlatformScopedStorageXFile.canWrite`, and `PlatformScopedStorageXDirectory.canWrite`.
* Fixes `UnsupportedError`s in default implementations not sending error to returned `Future`.
* Updates documentation to more consistently use `resource` and `container`.
* Updates minimum supported SDK version to Flutter 3.44/Dart 3.12.

## 1.0.0

* Initial release.
