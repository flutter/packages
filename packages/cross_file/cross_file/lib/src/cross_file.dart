// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter/foundation.dart' show internal, protected;

import 'cross_entity.dart';
import 'file_system/file_system_cross_file.dart';
import 'scoped_storage/scoped_storage_cross_file.dart';

/// A reference to a data resource.
///
/// See also:
///
/// * [FileSystemXFile], the `XFile` implementation for a local data resource
///   on the file system.
/// * [ScopedStorageXFile], the `XFile` implementation for a data resource
///   within a device's scoped storage.
abstract base class XFile extends XEntity {
  /// Constructs a [XFile] from a specific platform implementation.
  @internal
  @protected
  XFile(PlatformXFile super.platform);

  /// Instantiates a [FileSystemXFile] as a reference to a local data resource
  /// on the file system.
  factory XFile.fileSystem({required String path}) {
    return FileSystemXFile(path);
  }

  /// Instantiates a [ScopedStorageXFile] as a reference to a data resource
  /// within a device's scoped storage.
  factory XFile.scopedStorage({required String uri}) {
    return ScopedStorageXFile(uri: uri);
  }

  /// Implementation of [XFile] for the current platform.
  @internal
  @override
  PlatformXFile get platform => super.platform as PlatformXFile;

  /// Date and time when the resource was last modified, if the information is
  /// available.
  Future<DateTime?> lastModified() async {
    assert(debugAssertNotDisposed());
    return platform.lastModified();
  }

  /// The length of the data represented by this uri, in bytes.
  ///
  /// Returns null if the information is not available.
  Future<int?> length() async {
    assert(debugAssertNotDisposed());
    return platform.length();
  }

  /// Creates a new independent Stream for the contents of this resource.
  ///
  /// If `start` is present, the resource will be read from byte-offset `start`.
  /// Otherwise from the beginning (index 0).
  ///
  /// If end is present, only bytes up to byte-index `end` will be read.
  /// Otherwise, until `end` of resource.
  ///
  /// Platforms may throw an exception if there is an error opening or reading
  /// the resource.
  Stream<Uint8List> openRead([int? start, int? end]) async* {
    assert(debugAssertNotDisposed());
    if (start != null && start < 0) {
      throw RangeError('`start` must be >= 0. start: $start');
    } else if (end != null && end <= (start ?? 0)) {
      throw RangeError(
        '`end` must be greater than 0 and greater than `start`. start: $start, end: $end',
      );
    }

    yield* platform.openRead(start, end);
  }

  /// Reads the entire resource contents as a list of bytes.
  ///
  /// Platforms may throw an exception if there is an error opening or reading
  /// the resource.
  Future<Uint8List> readAsBytes() async {
    assert(debugAssertNotDisposed());
    return platform.readAsBytes();
  }

  /// Reads the entire resource contents as a string using the given [Encoding].
  ///
  /// Platforms may throw an exception if there is an error opening or reading
  /// the resource.
  Future<String> readAsString({Encoding encoding = utf8}) async {
    assert(debugAssertNotDisposed());
    return platform.readAsString(encoding: encoding);
  }

  /// The name of the resource represented by this object or null if the
  /// resource doesn't exist or information is not available.
  ///
  /// If the resource is identified by a path, only the base name of the
  /// resource will be included in the name.
  Future<String?> name() async {
    assert(debugAssertNotDisposed());
    return platform.name();
  }

  /// Creates a new independent [StreamSink] for the resource.
  ///
  /// This overwrites the contents of the resource.
  ///
  /// If an error occurs while opening or writing to the resource, the
  /// [Future]s returned by [StreamSink.done] and [StreamSink.close] will
  /// complete with an error.
  StreamSink<Uint8List> openWrite() {
    assert(debugAssertNotDisposed());
    return platform.openWrite(const PlatformOpenWriteParams());
  }

  /// Writes a string to a resource.
  ///
  /// This overwrites the contents of the resource.
  ///
  /// Platforms may throw an exception if there is an error opening or writing
  /// to the resource.
  Future<void> writeAsString(String contents, {Encoding encoding = utf8}) async {
    assert(debugAssertNotDisposed());
    return platform.writeAsString(PlatformWriteAsStringParams(contents, encoding: encoding));
  }

  /// Deletes the resource.
  ///
  /// Platforms may throw an exception if there is an error deleting the
  /// resource.
  Future<void> delete() async {
    assert(debugAssertNotDisposed());
    return platform.delete(const PlatformFileDeleteParams());
  }
}
