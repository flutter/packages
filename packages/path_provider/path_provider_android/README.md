# path\_provider\_android

The Android implementation of [`path_provider`][1].

## Usage

This package is [endorsed][2], which means you can simply use `path_provider`
normally. This package will be automatically included in your app when you do,
so you do not need to add it to your `pubspec.yaml`.

However, if you `import` this package to use any of its APIs directly, you
should add it to your `pubspec.yaml` as usual.

## Underlying platform APIs

The following table lists the Android API that each `path_provider` method is
built on. All of them are called on the application [`Context`][3].

| `path_provider` method | Android API |
| :--- | :--- |
| `getTemporaryDirectory` | [`Context.getCacheDir()`][4] |
| `getApplicationSupportDirectory` | [`Context.getFilesDir()`][5] |
| `getApplicationDocumentsDirectory` | [`Context.getDir("flutter", Context.MODE_PRIVATE)`][6] |
| `getApplicationCacheDirectory` | [`Context.getCacheDir()`][4] |
| `getExternalStorageDirectory` | [`Context.getExternalFilesDir(null)`][7] |
| `getExternalCacheDirectories` | [`Context.getExternalCacheDirs()`][8] |
| `getExternalStorageDirectories` | [`Context.getExternalFilesDirs(type)`][9] |
| `getDownloadsDirectory` | The first directory returned by [`Context.getExternalFilesDirs(Environment.DIRECTORY_DOWNLOADS)`][9] |

Notes:

* `getTemporaryDirectory` and `getApplicationCacheDirectory` return the same
  directory.
* `getDownloadsDirectory` returns an app-specific directory on external
  storage, not the shared `Download` directory of the device.
* The `type` passed to `getExternalStorageDirectories` is converted to the
  matching [`Environment.DIRECTORY_*`][10] constant. When it is omitted, `null`
  is passed to `getExternalFilesDirs`.
* `getLibraryDirectory` is not supported.

[1]: https://pub.dev/packages/path_provider
[2]: https://flutter.dev/to/endorsed-federated-plugin
[3]: https://developer.android.com/reference/android/content/Context
[4]: https://developer.android.com/reference/android/content/Context#getCacheDir()
[5]: https://developer.android.com/reference/android/content/Context#getFilesDir()
[6]: https://developer.android.com/reference/android/content/Context#getDir(java.lang.String,%20int)
[7]: https://developer.android.com/reference/android/content/Context#getExternalFilesDir(java.lang.String)
[8]: https://developer.android.com/reference/android/content/Context#getExternalCacheDirs()
[9]: https://developer.android.com/reference/android/content/Context#getExternalFilesDirs(java.lang.String)
[10]: https://developer.android.com/reference/android/os/Environment
