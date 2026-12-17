// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';

final class TestCrossFilePlatform extends CrossFilePlatform {
  TestCrossFilePlatform({
    this.onCreatePlatformFileSystemXFile,
    this.onCreatePlatformFileSystemXDirectory,
    this.onCreatePlatformScopedStorageXFile,
    this.onCreatePlatformScopedStorageXDirectory,
  });

  PlatformFileSystemXFile Function(PlatformFileSystemXFileCreationParams params)?
  onCreatePlatformFileSystemXFile;

  PlatformFileSystemXDirectory Function(PlatformFileSystemXDirectoryCreationParams params)?
  onCreatePlatformFileSystemXDirectory;

  PlatformScopedStorageXFile Function(PlatformScopedStorageXFileCreationParams params)?
  onCreatePlatformScopedStorageXFile;

  PlatformScopedStorageXDirectory Function(PlatformScopedStorageXDirectoryCreationParams params)?
  onCreatePlatformScopedStorageXDirectory;

  @override
  PlatformFileSystemXFile createPlatformFileSystemXFile(
    PlatformFileSystemXFileCreationParams params,
  ) {
    return onCreatePlatformFileSystemXFile?.call(params) ?? TestFileSystemXFile(params);
  }

  @override
  PlatformFileSystemXDirectory createPlatformFileSystemXDirectory(
    PlatformFileSystemXDirectoryCreationParams params,
  ) {
    return onCreatePlatformFileSystemXDirectory?.call(params) ?? TestFileSystemXDirectory(params);
  }

  @override
  PlatformScopedStorageXFile createPlatformScopedStorageXFile(
    PlatformScopedStorageXFileCreationParams params,
  ) {
    return onCreatePlatformScopedStorageXFile?.call(params) ?? TestScopedStorageXFile(params);
  }

  @override
  PlatformScopedStorageXDirectory createPlatformScopedStorageXDirectory(
    PlatformScopedStorageXDirectoryCreationParams params,
  ) {
    return onCreatePlatformScopedStorageXDirectory?.call(params) ??
        TestScopedStorageXDirectory(params);
  }
}

final class TestFileSystemXFile extends PlatformFileSystemXFile {
  TestFileSystemXFile(
    super.params, {
    this.onExists,
    this.onLastModified,
    this.onLength,
    this.onName,
    this.onOpenRead,
    this.onReadAsBytes,
    this.onReadAsString,
    this.onWriteAsBytes,
    this.onWriteAsString,
    this.onOpenWrite,
    this.onDelete,
  }) : super.implementation();

  Future<bool> Function()? onExists;
  Future<DateTime?> Function()? onLastModified;
  Future<int?> Function()? onLength;
  Future<String?> Function()? onName;
  Stream<Uint8List> Function()? onOpenRead;
  Future<Uint8List> Function()? onReadAsBytes;
  Future<String> Function({required Encoding encoding})? onReadAsString;
  Future<TestFileSystemXFile> Function(Uint8List bytes)? onWriteAsBytes;
  Future<PlatformFileSystemXFile> Function(PlatformWriteAsStringParams params)? onWriteAsString;
  StreamSink<Uint8List> Function(PlatformOpenWriteParams params)? onOpenWrite;
  Future<void> Function(PlatformFileDeleteParams params)? onDelete;

  @override
  Future<bool> exists() async {
    return await onExists?.call() ?? false;
  }

  @override
  Future<DateTime?> lastModified() async {
    return await onLastModified?.call();
  }

  @override
  Future<int?> length() async {
    return await onLength?.call();
  }

  @override
  Future<String?> name() async {
    return await onName?.call();
  }

  @override
  Stream<Uint8List> openRead([int? start, int? end]) async* {
    if (onOpenRead != null) {
      yield* onOpenRead!.call();
    }
  }

  @override
  Future<Uint8List> readAsBytes() async {
    return await onReadAsBytes?.call() ?? Uint8List(0);
  }

  @override
  Future<String> readAsString({Encoding encoding = utf8}) async {
    return await onReadAsString?.call(encoding: encoding) ?? '';
  }

  @override
  Future<PlatformFileSystemXFile> writeAsBytes(PlatformWriteAsBytesParams params) async {
    if (onWriteAsBytes != null) {
      return onWriteAsBytes!.call(params.bytes);
    }

    throw UnimplementedError();
  }

  @override
  Future<PlatformFileSystemXFile> writeAsString(PlatformWriteAsStringParams params) async {
    if (onWriteAsString != null) {
      return onWriteAsString!(params);
    }
    throw UnimplementedError();
  }

  @override
  StreamSink<Uint8List> openWrite(PlatformOpenWriteParams params) {
    if (onOpenWrite != null) {
      return onOpenWrite!(params);
    }
    throw UnimplementedError();
  }

  @override
  Future<void> delete(PlatformFileDeleteParams params) async {
    await onDelete?.call(params);
  }
}

final class TestFileSystemXDirectory extends PlatformFileSystemXDirectory {
  TestFileSystemXDirectory(
    super.params, {
    this.onExists,
    this.onList,
    this.onCreateFile,
    this.onCreateDirectory,
    this.onDelete,
  }) : super.implementation();

  Future<bool> Function()? onExists;
  Stream<PlatformXEntity> Function(PlatformListParams params)? onList;
  Future<PlatformXFile> Function(PlatformCreateFileParams params)? onCreateFile;
  Future<PlatformFileSystemXDirectory> Function(PlatformCreateDirectoryParams params)?
  onCreateDirectory;
  Future<bool> Function(PlatformDirectoryDeleteParams params)? onDelete;

  @override
  Future<bool> exists() async {
    return await onExists?.call() ?? false;
  }

  @override
  Stream<PlatformXEntity> list(PlatformListParams params) async* {
    if (onList != null) {
      yield* onList!.call(params);
    }
  }

  @override
  Future<PlatformXFile> createFile(PlatformCreateFileParams params) async {
    if (onCreateFile != null) {
      return onCreateFile!(params);
    }
    throw UnimplementedError();
  }

  @override
  Future<PlatformFileSystemXDirectory> createDirectory(PlatformCreateDirectoryParams params) async {
    if (onCreateDirectory != null) {
      return onCreateDirectory!(params);
    }
    throw UnimplementedError();
  }

  @override
  Future<bool> delete(PlatformDirectoryDeleteParams params) async {
    return await onDelete?.call(params) ?? false;
  }
}

final class TestScopedStorageXFile extends PlatformScopedStorageXFile {
  TestScopedStorageXFile(
    super.params, {
    this.onCanRead,
    this.onCanWrite,
    this.onExists,
    this.onLastModified,
    this.onLength,
    this.onName,
    this.onOpenRead,
    this.onReadAsBytes,
    this.onReadAsString,
    this.onDispose,
    this.onWriteAsString,
    this.onOpenWrite,
    this.onDelete,
  }) : super.implementation();

  Future<bool> Function()? onCanRead;
  Future<bool> Function()? onCanWrite;
  Future<bool> Function()? onExists;
  Future<DateTime?> Function()? onLastModified;
  Future<int?> Function()? onLength;
  Future<String?> Function()? onName;
  Stream<Uint8List> Function()? onOpenRead;
  Future<Uint8List> Function()? onReadAsBytes;
  Future<String> Function({required Encoding encoding})? onReadAsString;
  Future<void> Function()? onDispose;
  Future<void> Function(PlatformWriteAsStringParams params)? onWriteAsString;
  StreamSink<Uint8List> Function(PlatformOpenWriteParams params)? onOpenWrite;
  Future<void> Function(PlatformFileDeleteParams params)? onDelete;

  @override
  Future<bool> canRead() async {
    return await onCanRead?.call() ?? false;
  }

  @override
  Future<bool> canWrite() async {
    return await onCanWrite?.call() ?? false;
  }

  @override
  Future<bool> exists() async {
    return await onExists?.call() ?? false;
  }

  @override
  Future<DateTime?> lastModified() async {
    return await onLastModified?.call();
  }

  @override
  Future<int?> length() async {
    return await onLength?.call();
  }

  @override
  Future<String?> name() async {
    return await onName?.call();
  }

  @override
  Stream<Uint8List> openRead([int? start, int? end]) async* {
    if (onOpenRead != null) {
      yield* onOpenRead!.call();
    }
  }

  @override
  Future<Uint8List> readAsBytes() async {
    return await onReadAsBytes?.call() ?? Uint8List(0);
  }

  @override
  Future<String> readAsString({Encoding encoding = utf8}) async {
    return await onReadAsString?.call(encoding: encoding) ?? '';
  }

  @override
  Future<void> dispose() async {
    return await onDispose?.call();
  }

  @override
  Future<void> writeAsString(PlatformWriteAsStringParams params) async {
    if (onWriteAsString != null) {
      return onWriteAsString!(params);
    }
    throw UnimplementedError();
  }

  @override
  StreamSink<Uint8List> openWrite(PlatformOpenWriteParams params) {
    if (onOpenWrite != null) {
      return onOpenWrite!(params);
    }
    throw UnimplementedError();
  }

  @override
  Future<void> delete(PlatformFileDeleteParams params) async {
    await onDelete?.call(params);
  }
}

final class TestScopedStorageXDirectory extends PlatformScopedStorageXDirectory {
  TestScopedStorageXDirectory(
    super.params, {
    this.onExists,
    this.onList,
    this.onCanRead,
    this.onCanWrite,
    this.onDispose,
    this.onCreateFile,
    this.onCreateDirectory,
    this.onDelete,
  }) : super.implementation();

  Future<bool> Function()? onExists;
  Stream<PlatformXEntity> Function(PlatformListParams params)? onList;
  Future<bool> Function()? onCanRead;
  Future<bool> Function()? onCanWrite;
  Future<void> Function()? onDispose;
  Future<PlatformXFile> Function(PlatformCreateFileParams params)? onCreateFile;
  Future<PlatformScopedStorageXDirectory> Function(PlatformCreateDirectoryParams params)?
  onCreateDirectory;
  Future<void> Function(PlatformDirectoryDeleteParams params)? onDelete;

  @override
  Future<bool> exists() async {
    return await onExists?.call() ?? false;
  }

  @override
  Future<bool> canRead() async {
    return await onCanRead?.call() ?? false;
  }

  @override
  Future<bool> canWrite() async {
    return await onCanWrite?.call() ?? false;
  }

  @override
  Stream<PlatformXEntity> list(PlatformListParams params) async* {
    if (onList != null) {
      yield* onList!.call(params);
    }
  }

  @override
  Future<void> dispose() async {
    return await onDispose?.call();
  }

  @override
  Future<PlatformXFile> createFile(PlatformCreateFileParams params) async {
    if (onCreateFile != null) {
      return onCreateFile!(params);
    }
    throw UnimplementedError();
  }

  @override
  Future<PlatformScopedStorageXDirectory> createDirectory(
    PlatformCreateDirectoryParams params,
  ) async {
    if (onCreateDirectory != null) {
      return onCreateDirectory!(params);
    }
    throw UnimplementedError();
  }

  @override
  Future<void> delete(PlatformDirectoryDeleteParams params) async {
    await onDelete?.call(params);
  }
}

final class TestXEntity extends PlatformXEntity {
  TestXEntity(super.params, {this.onExists, this.onDispose});

  Future<bool> Function()? onExists;

  Future<void> Function()? onDispose;

  @override
  Future<bool> exists() async {
    return await onExists?.call() ?? false;
  }

  @override
  Future<void> dispose() async => onDispose?.call();
}
