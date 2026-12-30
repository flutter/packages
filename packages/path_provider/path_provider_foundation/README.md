# path\_provider\_foundation

The iOS and macOS implementation of [`path_provider`][1].

## Usage

This package is [endorsed][2], which means you can simply use `path_provider`
normally. This package will be automatically included in your app when you do,
so you do not need to add it to your `pubspec.yaml`.

However, if you `import` this package to use any of its APIs directly, you
should add it to your `pubspec.yaml` as usual.

## Underlying platform APIs

Directories are looked up with [`NSSearchPathForDirectoriesInDomains`][3] in
the user domain (`NSUserDomainMask`). The following table lists the
[`NSSearchPathDirectory`][4] value that each `path_provider` method uses.

| `path_provider` method | `NSSearchPathDirectory` |
| :--- | :--- |
| `getTemporaryDirectory` | `NSCachesDirectory` |
| `getApplicationSupportDirectory` | `NSApplicationSupportDirectory` |
| `getLibraryDirectory` | `NSLibraryDirectory` |
| `getApplicationDocumentsDirectory` | `NSDocumentDirectory` |
| `getApplicationCacheDirectory` | `NSCachesDirectory` |
| `getDownloadsDirectory` | `NSDownloadsDirectory` |

Notes:

* On macOS, the bundle identifier of the application is appended to the
  `NSApplicationSupportDirectory` and `NSCachesDirectory` paths, since
  non-sandboxed apps share those directories with other applications. This is
  not done on iOS.
* `getApplicationSupportDirectory` and `getApplicationCacheDirectory` create
  the directory if it does not exist.
* `getExternalStorageDirectory`, `getExternalCacheDirectories`, and
  `getExternalStorageDirectories` are not supported.
* `PathProviderFoundation.getContainerPath`, which is only supported on iOS,
  uses [`containerURLForSecurityApplicationGroupIdentifier:`][5].

[1]: https://pub.dev/packages/path_provider
[2]: https://flutter.dev/to/endorsed-federated-plugin
[3]: https://developer.apple.com/documentation/foundation/nssearchpathfordirectoriesindomains(_:_:_:)
[4]: https://developer.apple.com/documentation/foundation/filemanager/searchpathdirectory
[5]: https://developer.apple.com/documentation/foundation/filemanager/containerurl(forsecurityapplicationgroupidentifier:)
