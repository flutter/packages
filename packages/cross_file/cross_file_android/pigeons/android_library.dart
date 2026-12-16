// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// ignore_for_file: avoid_unused_constructor_parameters

import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/android_library.g.dart',
    kotlinOut:
        'android/src/main/kotlin/dev/flutter/packages/crossfileandroid/proxies/AndroidLibrary.g.kt',
    kotlinOptions: KotlinOptions(package: 'dev.flutter.packages.crossfileandroid.proxies'),
    copyrightHeader: 'pigeons/copyright.txt',
  ),
)
/// Representation of a document backed by either a
/// android.provider.DocumentsProvider or a raw file on disk.
///
/// See https://developer.android.com/reference/androidx/documentfile/provider/DocumentFile.
@ProxyApi(
  kotlinOptions: KotlinProxyApiOptions(
    fullClassName: 'androidx.documentfile.provider.DocumentFile',
  ),
)
abstract class DocumentFile {
  /// Create a DocumentFile representing the single document at the given Uri.
  DocumentFile.fromSingleUri(String singleUri);

  /// Create a DocumentFile representing the document tree rooted at the given
  /// Uri.
  DocumentFile.fromTreeUri(String treeUri);

  /// Indicates whether the current context is allowed to read from this file.
  bool canRead();

  /// Indicates whether the current context is allowed to write to this file.
  bool canWrite();

  /// Deletes this file.
  bool delete();

  /// Returns a boolean indicating whether this file can be found.
  bool exists();

  /// Returns the time when this file was last modified, measured in
  /// milliseconds since January 1st, 1970, midnight.
  int lastModified();

  /// Returns the length of this file in bytes.
  int length();

  /// Indicates if this file represents a *file*.
  bool isFile();

  /// Indicates if this file represents a *directory*.
  bool isDirectory();

  /// Returns an list of files contained in the directory represented by this
  /// file.
  List<DocumentFile> listFiles();

  /// A Uri for the underlying document represented by this file.
  String getUri();

  /// Returns the display name of this document.
  String? getName();

  /// Create a new document as a direct child of this directory.
  DocumentFile? createFile(String displayName);

  /// Create a new directory as a direct child of this directory.
  DocumentFile? createDirectory(String displayName);
}

/// This class provides applications access to the content model.
///
/// See https://developer.android.com/reference/kotlin/android/content/ContentResolver
@ProxyApi(kotlinOptions: KotlinProxyApiOptions(fullClassName: 'android.content.ContentResolver'))
abstract class ContentResolver {
  /// Helper field for accessing the `ContentResolver` from the current Android
  /// `Context`.
  @static
  late final ContentResolver instance;

  /// Open a stream on to the content associated with a content URI.
  InputStream? openInputStream(String uri);

  /// Opens an OutputStream on the given URI in write mode ("w"), truncating
  /// existing content when the returned descriptor refers to a whole regular
  /// file opened for writing at offset 0.
  OutputStream? openOutputStream(String uri);

  /// Open a stream on to the content associated with a content URI.
  OutputStream? openOutputStreamWithMode(String uri, String mode);
}

/// This abstract class is the superclass of all classes representing an input
/// stream of bytes.
///
/// See https://developer.android.com/reference/java/io/InputStream.
@ProxyApi(kotlinOptions: KotlinProxyApiOptions(fullClassName: 'java.io.InputStream'))
abstract class InputStream {
  /// Read up to a `maxLength` of bytes from the input stream.
  ///
  /// Returns a `Uint8List` with a length of the bytes read even if it less than
  /// `maxLength`.
  Uint8List readBytes(int maxLength);

  /// Reads all remaining bytes from the input stream.
  Uint8List readAllBytes();

  /// Skips over and discards n bytes of data from this input stream.
  int skip(int n);

  /// Closes this input stream and releases any system resources associated with
  /// the stream.
  void close();
}

/// This abstract class is the superclass of all classes representing an output
/// stream of bytes.
///
/// See https://developer.android.com/reference/java/io/OutputStream
@ProxyApi(kotlinOptions: KotlinProxyApiOptions(fullClassName: 'java.io.OutputStream'))
abstract class OutputStream {
  /// Writes bytes from the specified byte array to this output stream.
  void write(Uint8List bytes);

  /// Closes this output stream and releases any system resources associated
  /// with this stream.
  void close();

  /// Flushes this output stream and forces any buffered output bytes to be
  /// written out.
  void flush();
}
