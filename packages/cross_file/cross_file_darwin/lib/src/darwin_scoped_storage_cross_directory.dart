// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:io';

import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:objective_c/objective_c.dart';
import 'package:path/path.dart' as path;

import 'darwin_scoped_storage_cross_file.dart';
import 'ffi_bindings.g.dart';
import 'security_scoped_resource.dart';

/// Implementation of [PlatformScopedStorageXDirectoryCreationParams] for iOS
/// and macOS.
@immutable
sealed class DarwinScopedStorageXDirectoryCreationParams
    extends PlatformScopedStorageXDirectoryCreationParams {
  /// Constructs a [DarwinScopedStorageXDirectoryCreationParams].
  const DarwinScopedStorageXDirectoryCreationParams({required super.uri});

  /// Constructs a [DarwinScopedStorageXDirectoryCreationParams] with a security
  /// scoped uri.
  ///
  /// `autoRevokeAccessToResource`: Whether the directory should revoke access
  /// to the URL when it is garbage collected. If
  /// [SecurityScopedDarwinScopedStorageXFile.dispose] is called first, access
  /// won't be revoked after garbage collection. See
  /// [NSURL.stopAccessingSecurityScopedResource](https://developer.apple.com/documentation/foundation/nsurl/stopaccessingsecurityscopedresource()).
  factory DarwinScopedStorageXDirectoryCreationParams.securityScoped({
    required String uri,
    bool autoRevokeAccessToResource = true,
  }) => SecurityScopedDarwinScopedStorageXDirectoryCreationParams(
    uri: uri,
    autoRevokeAccessToResource: autoRevokeAccessToResource,
  );
}

/// Creation parameters for [SecurityScopedDarwinScopedStorageXDirectory].
@immutable
base class SecurityScopedDarwinScopedStorageXDirectoryCreationParams
    extends DarwinScopedStorageXDirectoryCreationParams {
  /// Constructs a [SecurityScopedDarwinScopedStorageXDirectoryCreationParams].
  SecurityScopedDarwinScopedStorageXDirectoryCreationParams({
    required super.uri,
    this.autoRevokeAccessToResource = true,
    @visibleForTesting Finalizer<String>? finalizer,
  }) : _finalizer = finalizer ?? SecurityScopedDarwinScopedStorageXDirectory._defaultFinalizer;

  /// Handles revoking access to the resource pointed to by a security-scoped
  /// URL.
  final Finalizer<String> _finalizer;

  /// Whether the directory should revoke access to the URL when it is garbage
  /// collected.
  ///
  /// See
  /// [NSURL.stopAccessingSecurityScopedResource](https://developer.apple.com/documentation/foundation/nsurl/stopaccessingsecurityscopedresource()).
  final bool autoRevokeAccessToResource;
}

/// Base implementation of [PlatformScopedStorageXDirectory] for iOS and macOS.
sealed class DarwinScopedStorageXDirectory extends PlatformScopedStorageXDirectory {
  factory DarwinScopedStorageXDirectory(PlatformScopedStorageXDirectoryCreationParams params) {
    return SecurityScopedDarwinScopedStorageXDirectory(params);
  }

  @protected
  DarwinScopedStorageXDirectory._(super.params) : super.implementation();
}

/// Implementation of [DarwinScopedStorageXDirectory] for interacting with a
/// security-scoped URL.
base class SecurityScopedDarwinScopedStorageXDirectory extends DarwinScopedStorageXDirectory
    with SecurityScopedDarwinScopedStorageXDirectoryExtension {
  /// Constructs a [SecurityScopedDarwinScopedStorageXDirectory].
  SecurityScopedDarwinScopedStorageXDirectory(super.params) : super._() {
    if (params.autoRevokeAccessToResource) {
      params._finalizer.attach(this, params.uri, detach: this);
    }
  }

  /// Default [Finalizer] instance for [SecurityScopedDarwinScopedStorageXDirectoryCreationParams._finalizer].
  static final Finalizer<String> _defaultFinalizer = Finalizer((String uri) {
    // Check that this is not called during a unit test.
    if (Platform.environment['FLUTTER_TEST'] != 'true') {
      final NSURL? url = NSURL.URLWithString(uri.toNSString());
      url?.stopAccessingSecurityScopedResource();
    }
  });

  bool _isDisposed = false;

  late final _directory = Directory.fromUri(Uri.parse(params.uri));

  @override
  late final SecurityScopedDarwinScopedStorageXDirectoryCreationParams params =
      super.params is SecurityScopedDarwinScopedStorageXDirectoryCreationParams
      ? super.params as SecurityScopedDarwinScopedStorageXDirectoryCreationParams
      : SecurityScopedDarwinScopedStorageXDirectoryCreationParams(uri: super.params.uri);

  @override
  SecurityScopedDarwinScopedStorageXDirectoryExtension? get extension => this;

  @override
  Future<bool> exists() async => _directory.existsSync();

  @override
  Stream<PlatformXEntity> list(PlatformListParams params) async* {
    await for (final FileSystemEntity entity in _directory.list()) {
      switch (entity) {
        case final Directory directory:
          yield DarwinScopedStorageXDirectory(
            DarwinScopedStorageXDirectoryCreationParams.securityScoped(
              uri: directory.uri.toString(),
              autoRevokeAccessToResource: this.params.autoRevokeAccessToResource,
            ),
          );
        case final File file:
          yield DarwinScopedStorageXFile(
            DarwinScopedStorageXFileCreationParams.securityScoped(
              uri: file.uri.toString(),
              autoRevokeAccessToResource: this.params.autoRevokeAccessToResource,
            ),
          );
      }
    }
  }

  @override
  Future<bool> canRead() async {
    return NSFileManager.getDefaultManager().isReadableFileAtPath(
      NSString(Uri.parse(params.uri).toFilePath()),
    );
  }

  @override
  Future<bool> startAccessingSecurityScopedResource() async {
    final NSURL? url = NSURL.URLWithString(NSString(params.uri));
    if (url == null) {
      return false;
    }
    return url.startAccessingSecurityScopedResource();
  }

  @override
  Future<void> stopAccessingSecurityScopedResource() async {
    final NSURL? url = NSURL.URLWithString(NSString(params.uri));
    url?.stopAccessingSecurityScopedResource();
  }

  @override
  Future<bool> canWrite() async {
    return NSFileManager.getDefaultManager().isWritableFileAtPath(
      NSString(Uri.parse(params.uri).toFilePath()),
    );
  }

  @override
  Future<PlatformXFile> createFile(PlatformCreateFileParams params) async {
    var newFile = File(path.join(_directory.path, params.name));
    newFile = await newFile.create();

    return DarwinScopedStorageXFile(
      DarwinScopedStorageXFileCreationParams.securityScoped(
        uri: newFile.uri.toString(),
        autoRevokeAccessToResource: this.params.autoRevokeAccessToResource,
      ),
    );
  }

  @override
  Future<PlatformXDirectory> createDirectory(PlatformCreateDirectoryParams params) async {
    var newDirectory = Directory(path.join(_directory.path, params.name));
    newDirectory = await newDirectory.create();

    return DarwinScopedStorageXDirectory(
      DarwinScopedStorageXDirectoryCreationParams.securityScoped(
        uri: newDirectory.uri.toString(),
        autoRevokeAccessToResource: this.params.autoRevokeAccessToResource,
      ),
    );
  }

  @override
  Future<void> delete(PlatformDirectoryDeleteParams params) => _directory.delete();

  @override
  Future<void> dispose() async {
    if (!_isDisposed) {
      _isDisposed = true;
      params._finalizer.detach(this);
      await stopAccessingSecurityScopedResource();
    }
  }
}

/// Provides platform-specific features for
/// [SecurityScopedDarwinScopedStorageXDirectory].
mixin SecurityScopedDarwinScopedStorageXDirectoryExtension
    implements PlatformScopedStorageXDirectoryExtension, SecurityScopedResource {}
