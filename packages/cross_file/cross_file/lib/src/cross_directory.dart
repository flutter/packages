// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter/foundation.dart' show internal, protected;

import 'cross_entity.dart';
import 'cross_file.dart';
import 'file_system/file_system_cross_directory.dart';
import 'file_system/file_system_cross_file.dart';
import 'scoped_storage/scoped_storage_cross_directory.dart';
import 'scoped_storage/scoped_storage_cross_file.dart';

/// A reference to a container of data resources.
///
/// Note: Not all platforms support accessing directories.
///
/// See also:
///
/// * [FileSystemXDirectory], the `XDirectory` implementation for a local data
///   resource on the file system.
/// * [ScopedStorageXDirectory], the `XDirectory` implementation for a directory
///   (or folder) within a device's scoped storage.
abstract base class XDirectory extends XEntity {
  /// Constructs a [XDirectory] from a specific platform implementation.
  @internal
  @protected
  XDirectory(PlatformXDirectory super.platform);

  /// Instantiates a [FileSystemXDirectory] as a reference to a directory
  /// (or folder) on the file system.
  factory XDirectory.fileSystem({required String path}) {
    return FileSystemXDirectory(path);
  }

  /// Instantiates a [ScopedStorageXFile] as a reference to a directory
  /// (or folder) on the file system within a device's scoped storage.
  factory XDirectory.scopedStorage({required String uri}) {
    return ScopedStorageXDirectory(uri: uri);
  }

  /// Implementation of [PlatformXDirectory] for the current platform.
  @internal
  @override
  PlatformXDirectory get platform => super.platform as PlatformXDirectory;

  /// Lists the sub-directories and files of this directory.
  ///
  /// The requirement to call [XEntity.dispose] on all returned entities is
  /// unlikely, but platform dependent. Implementations of
  /// `PlatformXDirectory.list()` are expected to not require per-child disposal
  /// and disposing the highest parent [XDirectory] should be sufficient.
  Stream<XEntity> list() async* {
    assert(debugAssertNotDisposed());

    // Converts PlatformXEntities to XEntities.
    yield* platform.list(const PlatformListParams()).map<XEntity>((PlatformXEntity entity) {
      switch (entity) {
        case PlatformScopedStorageXFile():
          return ScopedStorageXFile.fromPlatform(entity);
        case PlatformScopedStorageXDirectory():
          return ScopedStorageXDirectory.fromPlatform(entity);
        case PlatformFileSystemXFile():
          return FileSystemXFile.fromPlatform(entity);
        case PlatformFileSystemXDirectory():
          return FileSystemXDirectory.fromPlatform(entity);
      }

      return XEntity(entity);
    });
  }

  /// Creates a resource in this container.
  ///
  /// `name`: Path excluded name of the resource being created.
  ///
  /// Platforms may throw an exception if there is an error creating the
  /// resource.
  Future<XFile> createFile(String name) async {
    assert(debugAssertNotDisposed());
    _validateCreateEntityName(name);

    final PlatformXFile file = await platform.createFile(PlatformCreateFileParams(name));

    switch (file) {
      case PlatformScopedStorageXFile():
        return ScopedStorageXFile.fromPlatform(file);
      case PlatformFileSystemXFile():
        return FileSystemXFile.fromPlatform(file);
      default:
        throw Exception('Unsupported XFile type was returned: ${file.runtimeType}');
    }
  }

  /// Creates a container in this container.
  ///
  /// `name`: Path excluded name of the container being created.
  ///
  /// Platforms may throw an exception if there is an error creating the
  /// container.
  Future<XDirectory> createDirectory(String name) async {
    assert(debugAssertNotDisposed());
    _validateCreateEntityName(name);

    final PlatformXDirectory directory = await platform.createDirectory(
      PlatformCreateDirectoryParams(name),
    );

    switch (directory) {
      case PlatformScopedStorageXDirectory():
        return ScopedStorageXDirectory.fromPlatform(directory);
      case PlatformFileSystemXDirectory():
        return FileSystemXDirectory.fromPlatform(directory);
      default:
        throw Exception('Unsupported XDirectory type was returned: ${directory.runtimeType}');
    }
  }

  /// Deletes the container.
  ///
  /// Platforms may throw an exception if there is an error deleting the
  /// container.
  Future<void> delete() async {
    assert(debugAssertNotDisposed());
    return platform.delete(const PlatformDirectoryDeleteParams());
  }

  void _validateCreateEntityName(String name) {
    if (name.isEmpty || name == '.' || name == '..' || name.contains('/') || name.contains(r'\')) {
      throw ArgumentError.value(
        name,
        'name',
        'Must be a non-empty single path segment without path separators.',
      );
    }
  }
}
