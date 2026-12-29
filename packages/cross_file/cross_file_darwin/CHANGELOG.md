## 1.2.0

* Adds implementation for `PlatformXFile.openWrite`, `PlatformXFile.writeAsString`,
  `PlatformXFile.delete`, `PlatformXDirectory.createFile`, `PlatformXDirectory.createDirectory`,
  `PlatformXDirectory.delete`, `PlatformScopedStorageXFile.canWrite`, and
  `PlatformScopedStorageXDirectory.canWrite`.

## 1.1.0

* Adds support to disable revoking access to the URL when the entity is garbage collected. See
  `DarwinScopedStorageXFileCreationParams.securityScoped(autoRevokeAccessToResource)` and
  `DarwinScopedStorageXDirectoryCreationParams.securityScoped(autoRevokeAccessToResource)`.
* Adds removal of `Finalizer` callback when security scoped implementations are disposed manually.
  This prevents a race condition where access to an entity could be lost from the garbage collection
  of another entity with the same URI.
* Updates minimum supported SDK version to Flutter 3.44/Dart 3.12.

## 1.0.0

* Initial release.
