# path\_provider\_linux

The linux implementation of [`path_provider`][1].

## Usage

This package is [endorsed][2], which means you can simply use `path_provider`
normally. This package will be automatically included in your app when you do,
so you do not need to add it to your `pubspec.yaml`.

However, if you `import` this package to use any of its APIs directly, you
should add it to your `pubspec.yaml` as usual.

## Underlying platform APIs

The following table lists where each `path_provider` method gets its path
from. XDG directories are looked up with [`package:xdg_directories`][3].

| `path_provider` method | Source |
| :--- | :--- |
| `getTemporaryDirectory` | The `TMPDIR` environment variable, or `/tmp` if it is unset or empty |
| `getApplicationSupportDirectory` | An application-specific subdirectory of the [XDG data home][4] (`XDG_DATA_HOME`) |
| `getApplicationDocumentsDirectory` | The `DOCUMENTS` [XDG user directory][5] |
| `getApplicationCacheDirectory` | An application-specific subdirectory of the [XDG cache home][4] (`XDG_CACHE_HOME`) |
| `getDownloadsDirectory` | The `DOWNLOAD` [XDG user directory][5] |

Notes:

* The application-specific subdirectory is named after the
  [`GApplication` ID][6] of the application, or after its executable if no
  application ID is available. If that directory does not exist but one named
  after the executable does, the existing directory is used, for compatibility
  with earlier versions of this package.
* `getApplicationSupportDirectory` and `getApplicationCacheDirectory` create
  the directory if it does not exist.
* `getLibraryDirectory`, `getExternalStorageDirectory`,
  `getExternalCacheDirectories`, and `getExternalStorageDirectories` are not
  supported.

[1]: https://pub.dev/packages/path_provider
[2]: https://flutter.dev/to/endorsed-federated-plugin
[3]: https://pub.dev/packages/xdg_directories
[4]: https://specifications.freedesktop.org/basedir-spec/latest/
[5]: https://www.freedesktop.org/wiki/Software/xdg-user-dirs/
[6]: https://docs.gtk.org/gio/method.Application.get_application_id.html
