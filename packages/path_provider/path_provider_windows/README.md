# path\_provider\_windows

The Windows implementation of [`path_provider`][1].

## Usage

This package is [endorsed][2], which means you can simply use `path_provider`
normally. This package will be automatically included in your app when you do,
so you do not need to add it to your `pubspec.yaml`.

However, if you `import` this package to use any of its APIs directly, you
should add it to your `pubspec.yaml` as usual.

## Underlying platform APIs

The following table lists the Win32 API that each `path_provider` method is
built on. Known folders are looked up with [`SHGetKnownFolderPath`][3], using
the listed [`KNOWNFOLDERID`][4].

| `path_provider` method | Win32 API |
| :--- | :--- |
| `getTemporaryDirectory` | [`GetTempPath`][5] |
| `getApplicationSupportDirectory` | An application-specific subdirectory of `FOLDERID_RoamingAppData` |
| `getApplicationDocumentsDirectory` | `FOLDERID_Documents` |
| `getApplicationCacheDirectory` | An application-specific subdirectory of `FOLDERID_LocalAppData` |
| `getDownloadsDirectory` | `FOLDERID_Downloads` |

Notes:

* The application-specific subdirectory is `CompanyName\ProductName`, using
  the values from the [`VERSIONINFO`][6] resource of the executable. If there
  is no `CompanyName`, only `ProductName` is used. If there is no
  `ProductName`, the name of the executable is used in its place.
* `getTemporaryDirectory`, `getApplicationSupportDirectory`, and
  `getApplicationCacheDirectory` create the directory if it does not exist.
* `getLibraryDirectory`, `getExternalStorageDirectory`,
  `getExternalCacheDirectories`, and `getExternalStorageDirectories` are not
  supported.

[1]: https://pub.dev/packages/path_provider
[2]: https://flutter.dev/to/endorsed-federated-plugin
[3]: https://learn.microsoft.com/windows/win32/api/shlobj_core/nf-shlobj_core-shgetknownfolderpath
[4]: https://learn.microsoft.com/windows/win32/shell/knownfolderid
[5]: https://learn.microsoft.com/windows/win32/api/fileapi/nf-fileapi-gettemppathw
[6]: https://learn.microsoft.com/windows/win32/menurc/versioninfo-resource
