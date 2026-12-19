// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import 'android_library.g.dart' as android;

/// Implementation of [PlatformScopedStorageXFile] for Android.
base class AndroidScopedStorageXFile extends PlatformScopedStorageXFile {
  /// Constructs an [AndroidScopedStorageXFile].
  AndroidScopedStorageXFile(super.params) : super.implementation();

  late final android.DocumentFile _documentFile = android.DocumentFile.fromSingleUri(
    singleUri: params.uri,
  );

  late final android.ContentResolver _contentResolver = android.ContentResolver.instance;

  /// Maximum number of bytes to read at a time from the native Android
  /// InputStream.
  ///
  /// Only visible for testing.
  ///
  /// This can be set to any arbitrary size, but 4KB was chosen because it seems
  /// like a good size that balances between minimizing disk size use and
  /// minimizing I/O operations.
  @visibleForTesting
  static const int maxByteArrayLen = 4 * 1024;

  @override
  Future<DateTime?> lastModified() async {
    final int msSinceEpoch = await _documentFile.lastModified();
    if (msSinceEpoch == 0) {
      return null;
    }

    return DateTime.fromMillisecondsSinceEpoch(msSinceEpoch);
  }

  @override
  Future<int?> length() async {
    final int length = await _documentFile.length();
    if (length == 0) {
      return null;
    }

    return length;
  }

  @override
  Stream<Uint8List> openRead([int? start, int? end]) async* {
    if (start != null && start < 0) {
      throw RangeError('`start` must be >= 0. start: $start');
    } else if (end != null && end <= (start ?? 0)) {
      throw RangeError(
        '`end` must be greater than 0 and greater than `start`. start: $start, end: $end',
      );
    }

    final android.InputStream? inputStream = await _contentResolver.openInputStream(params.uri);
    if (inputStream case final android.InputStream inputStream) {
      int currentByteIndex = start ?? 0;

      try {
        if (currentByteIndex > 0) {
          await inputStream.skip(currentByteIndex);
        }

        Uint8List chunk = await inputStream.readBytes(maxByteArrayLen);
        while (chunk.isNotEmpty && (end == null || currentByteIndex < end)) {
          if (end == null) {
            yield chunk;
          } else {
            yield Uint8List.sublistView(chunk, 0, min(chunk.length, end - currentByteIndex));
          }
          currentByteIndex += chunk.length;

          chunk = await inputStream.readBytes(maxByteArrayLen);
        }
      } finally {
        await inputStream.close();
      }
    } else {
      throw NullInputStreamException(params.uri);
    }
  }

  @override
  Future<Uint8List> readAsBytes() async {
    final android.InputStream? inputStream = await _contentResolver.openInputStream(params.uri);
    if (inputStream case final android.InputStream inputStream) {
      try {
        return await inputStream.readAllBytes();
      } finally {
        await inputStream.close();
      }
    }

    throw NullInputStreamException(params.uri);
  }

  @override
  Future<String> readAsString({Encoding encoding = utf8}) async {
    return encoding.decodeStream(openRead());
  }

  @override
  Future<bool> canRead() => _documentFile.canRead();

  @override
  Future<bool> exists() async {
    return await _documentFile.exists() && await _documentFile.isFile();
  }

  @override
  Future<String?> name() => _documentFile.getName();

  @override
  Future<bool> canWrite() => _documentFile.canWrite();

  @override
  StreamSink<Uint8List> openWrite(PlatformOpenWriteParams params) {
    final Future<android.OutputStream> outputStreamFuture = _getOutputStream(this.params.uri)
      ..ignore();
    return _IOSinkWrapper(IOSink(_AndroidStreamConsumer(outputStreamFuture)));
  }

  @override
  Future<void> writeAsString(PlatformWriteAsStringParams params) async {
    final List<int> contents = params.encoding.encode(params.contents);
    final android.OutputStream outputStream = await _getOutputStream(this.params.uri);

    try {
      await outputStream.write(Uint8List.fromList(contents));
      await outputStream.flush();
    } finally {
      await outputStream.close();
    }
  }

  @override
  Future<void> delete(PlatformFileDeleteParams params) async {
    final bool fileDeleted = await _documentFile.delete();
    if (!fileDeleted) {
      throw Exception('Failed to delete file with uri: ${this.params.uri}');
    }
  }

  @override
  Future<void> dispose() async {
    // Reference to the resource does not need to be released.
  }

  Future<android.OutputStream> _getOutputStream(String uri) async {
    android.OutputStream? outputStream;

    // Attempt to retrieve output stream using mode `wt` to consistently
    // truncate the file when writing. Starting with Android 10, mode `w` is not
    // guaranteed to truncate and depends on the provider.
    try {
      outputStream = await _contentResolver.openOutputStreamWithMode(uri, 'wt');
    } catch (_) {}

    // Opening output stream without setting mode will attempt to handle
    // truncation regardless of provider. May still not truncate on some older
    // version of Android. See b/180526528.
    outputStream ??= await _contentResolver.openOutputStream(uri);

    if (outputStream == null) {
      throw NullOutputStreamException(uri);
    }

    return outputStream;
  }
}

/// Error thrown when the native [android.InputStream] is not accessible.
final class NullInputStreamException implements Exception {
  /// Constructs a [NullInputStreamException].
  NullInputStreamException(this.uri);

  /// The URI for the requested input stream.
  final String uri;

  @override
  String toString() {
    return 'NullInputStreamException: Failed to get native InputStream from file with path: $uri. '
        'App may not have permissions to access file.';
  }
}

/// Error thrown when the native [android.OutputStream] is not accessible.
final class NullOutputStreamException implements Exception {
  /// Constructs a [NullOutputStreamException].
  NullOutputStreamException(this.uri);

  /// The URI for the requested output stream.
  final String uri;

  @override
  String toString() {
    return 'NullOutputStreamException: Failed to get native OutputStream from file with path: $uri. '
        'App may not have permissions to access file.';
  }
}

class _AndroidStreamConsumer implements StreamConsumer<List<int>> {
  _AndroidStreamConsumer(this.outputStreamFuture);

  final Future<android.OutputStream> outputStreamFuture;
  bool _isClosed = false;

  @override
  Future<void> addStream(Stream<List<int>> stream) async {
    final android.OutputStream outputStream = await outputStreamFuture;

    try {
      await for (final List<int> data in stream) {
        await outputStream.write(data is Uint8List ? data : Uint8List.fromList(data));
      }
    } catch (exception) {
      _isClosed = true;
      try {
        await outputStream.close();
      } catch (_) {}
      rethrow;
    }
  }

  @override
  Future<void> close() async {
    if (!_isClosed) {
      _isClosed = true;
      final android.OutputStream outputStream = await outputStreamFuture;
      try {
        await outputStream.flush();
      } catch (_) {
        try {
          await outputStream.close();
        } catch (_) {}
        rethrow;
      }

      await outputStream.close();
    }
  }
}

// A wrapper is necessary because the `IOSink` can't be cast to a
// `StreamSink<Uint8List>`.
class _IOSinkWrapper implements StreamSink<Uint8List> {
  _IOSinkWrapper(this._ioSink);

  final IOSink _ioSink;

  @override
  void add(Uint8List event) => _ioSink.add(event);

  @override
  void addError(Object error, [StackTrace? stackTrace]) => _ioSink.addError(error, stackTrace);

  @override
  Future<dynamic> addStream(Stream<Uint8List> stream) => _ioSink.addStream(stream);

  @override
  Future<dynamic> close() => _ioSink.close();

  @override
  Future<dynamic> get done => _ioSink.done;
}
