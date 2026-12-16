// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:ui';

import 'package:cross_file_platform_interface/cross_file_platform_interface.dart';
import 'package:flutter/foundation.dart';
import 'package:objective_c/objective_c.dart';
import 'package:path/path.dart' as path;

import 'byte_range_filter.dart';
import 'cross_file_darwin_apis.g.dart';
import 'ffi_bindings.g.dart';
import 'security_scoped_resource.dart';

/// Base implementation of [PlatformScopedStorageXFileCreationParams] for iOS
/// and macOS.
sealed class DarwinScopedStorageXFileCreationParams
    extends PlatformScopedStorageXFileCreationParams {
  /// Constructs a [DarwinScopedStorageXFileCreationParams].
  const DarwinScopedStorageXFileCreationParams({required super.uri});

  /// Constructs a [DarwinScopedStorageXFileCreationParams] with a security
  /// scoped uri.
  ///
  /// `autoRevokeAccessToResource`: Whether the file should revoke access
  /// to the URL when it is garbage collected. If
  /// [SecurityScopedDarwinScopedStorageXFile.dispose] is called first, access
  /// won't be revoked after garbage collection. See
  /// [NSURL.stopAccessingSecurityScopedResource](https://developer.apple.com/documentation/foundation/nsurl/stopaccessingsecurityscopedresource()).
  factory DarwinScopedStorageXFileCreationParams.securityScoped({
    required String uri,
    bool autoRevokeAccessToResource = true,
  }) => SecurityScopedDarwinScopedStorageXFileCreationParams(
    uri: uri,
    autoRevokeAccessToResource: autoRevokeAccessToResource,
  );

  /// Constructs a [DarwinScopedStorageXFileCreationParams] with an asset
  /// identifier from the Photos Library.
  factory DarwinScopedStorageXFileCreationParams.photoKit({required String localIdentifier}) =>
      PhotoKitDarwinScopedStorageXFileCreationParams(localIdentifier: localIdentifier);
}

/// Creation parameters for [SecurityScopedDarwinScopedStorageXFile].
@immutable
base class SecurityScopedDarwinScopedStorageXFileCreationParams
    extends DarwinScopedStorageXFileCreationParams {
  /// Constructs a [SecurityScopedDarwinScopedStorageXFileCreationParams].
  SecurityScopedDarwinScopedStorageXFileCreationParams({
    required super.uri,
    this.autoRevokeAccessToResource = true,
    @visibleForTesting Finalizer<String>? finalizer,
  }) : _finalizer = finalizer ?? SecurityScopedDarwinScopedStorageXFile._defaultFinalizer;

  /// Handles revoking access to the resource pointed to by a security-scoped
  /// URL.
  final Finalizer<String> _finalizer;

  /// Whether the file should revoke access to the URL when it is garbage
  /// collected.
  ///
  /// See
  /// [NSURL.stopAccessingSecurityScopedResource](https://developer.apple.com/documentation/foundation/nsurl/stopaccessingsecurityscopedresource()).
  final bool autoRevokeAccessToResource;
}

/// Creation parameters for [PhotoKitDarwinScopedStorageXFile].
@immutable
base class PhotoKitDarwinScopedStorageXFileCreationParams
    extends DarwinScopedStorageXFileCreationParams {
  /// Constructs a [PhotoKitDarwinScopedStorageXFileCreationParams].
  const PhotoKitDarwinScopedStorageXFileCreationParams({required String localIdentifier})
    : super(uri: localIdentifier);
}

/// Base implementation of [PlatformScopedStorageXFile] for iOS and macOS.
sealed class DarwinScopedStorageXFile extends PlatformScopedStorageXFile {
  factory DarwinScopedStorageXFile(PlatformScopedStorageXFileCreationParams params) {
    return switch (params) {
      final SecurityScopedDarwinScopedStorageXFileCreationParams securityScopedParams =>
        SecurityScopedDarwinScopedStorageXFile(securityScopedParams),
      final PhotoKitDarwinScopedStorageXFileCreationParams photoKitParams =>
        PhotoKitDarwinScopedStorageXFile(photoKitParams),
      _ => SecurityScopedDarwinScopedStorageXFile(params),
    };
  }

  @protected
  DarwinScopedStorageXFile._(super.params) : super.implementation();
}

/// Implementation of [DarwinScopedStorageXFile] for interacting with a
/// security-scoped URL.
base class SecurityScopedDarwinScopedStorageXFile extends DarwinScopedStorageXFile
    with SecurityScopedDarwinScopedStorageXFileExtension {
  /// Constructs a [SecurityScopedDarwinScopedStorageXFile].
  SecurityScopedDarwinScopedStorageXFile(super.params) : super._() {
    if (params.autoRevokeAccessToResource) {
      params._finalizer.attach(this, params.uri, detach: this);
    }
  }

  /// Default [Finalizer] instance for [SecurityScopedDarwinScopedStorageXFileCreationParams._finalizer].
  static final Finalizer<String> _defaultFinalizer = Finalizer((String uri) {
    // Check that this is not called during a unit test.
    if (Platform.environment['FLUTTER_TEST'] != 'true') {
      final NSURL? url = NSURL.URLWithString(uri.toNSString());
      url?.stopAccessingSecurityScopedResource();
    }
  });

  bool _isDisposed = false;

  late final _file = File.fromUri(Uri.parse(params.uri));

  @override
  late final SecurityScopedDarwinScopedStorageXFileCreationParams params =
      super.params is SecurityScopedDarwinScopedStorageXFileCreationParams
      ? super.params as SecurityScopedDarwinScopedStorageXFileCreationParams
      : SecurityScopedDarwinScopedStorageXFileCreationParams(uri: super.params.uri);

  @override
  SecurityScopedDarwinScopedStorageXFileExtension? get extension => this;

  @override
  Future<DateTime?> lastModified() async {
    try {
      return _file.lastModifiedSync();
    } on FileSystemException {
      return null;
    }
  }

  @override
  Future<int?> length() async {
    try {
      return _file.lengthSync();
    } on FileSystemException {
      return null;
    }
  }

  @override
  Stream<Uint8List> openRead([int? start, int? end]) => _file.openRead(start, end).cast();

  @override
  Future<Uint8List> readAsBytes() => _file.readAsBytes();

  @override
  Future<String> readAsString({Encoding encoding = utf8}) => _file.readAsString(encoding: encoding);

  @override
  Future<bool> canRead() async {
    return NSFileManager.getDefaultManager().isReadableFileAtPath(
      Uri.parse(params.uri).toFilePath().toNSString(),
    );
  }

  @override
  Future<bool> canWrite() async {
    return NSFileManager.getDefaultManager().isWritableFileAtPath(
      Uri.parse(params.uri).toFilePath().toNSString(),
    );
  }

  @override
  StreamSink<Uint8List> openWrite(PlatformOpenWriteParams params) {
    return _IOSinkWrapper(_file.openWrite());
  }

  @override
  Future<void> writeAsString(PlatformWriteAsStringParams params) =>
      _file.writeAsString(params.contents, encoding: params.encoding);

  @override
  Future<void> delete(PlatformFileDeleteParams params) => _file.delete();

  @override
  Future<bool> exists() async => _file.existsSync();

  @override
  Future<String?> name() async => path.basename(_file.path);

  @override
  Future<bool> startAccessingSecurityScopedResource() async {
    final NSURL? url = NSURL.URLWithString(params.uri.toNSString());
    if (url == null) {
      return false;
    }
    return url.startAccessingSecurityScopedResource();
  }

  @override
  Future<void> stopAccessingSecurityScopedResource() async {
    final NSURL? url = NSURL.URLWithString(params.uri.toNSString());
    url?.stopAccessingSecurityScopedResource();
  }

  @override
  Future<void> dispose() async {
    if (!_isDisposed) {
      _isDisposed = true;
      params._finalizer.detach(this);
      await stopAccessingSecurityScopedResource();
    }
  }
}

/// Implementation of [DarwinScopedStorageXFile] as a representation of a
/// image, video, or Live Photo in the Photos library.
base class PhotoKitDarwinScopedStorageXFile extends DarwinScopedStorageXFile
    with PhotoKitDarwinScopedStorageXFileExtension {
  /// Constructs a [PhotoKitDarwinScopedStorageXFile].
  PhotoKitDarwinScopedStorageXFile(super.params) : super._();

  @override
  late final PhotoKitDarwinScopedStorageXFileCreationParams params =
      super.params is PhotoKitDarwinScopedStorageXFileCreationParams
      ? super.params as PhotoKitDarwinScopedStorageXFileCreationParams
      : PhotoKitDarwinScopedStorageXFileCreationParams(localIdentifier: super.params.uri);

  @override
  PhotoKitDarwinScopedStorageXFileExtension? get extension => this;

  @override
  Future<DateTime?> lastModified() async {
    if (_tryGetAsset(identifier: params.uri) case final PHAsset asset) {
      final NSDate? date = asset.modificationDate;
      if (date != null) {
        return DateTime.fromMillisecondsSinceEpoch((date.timeIntervalSince1970 * 1000).round());
      }
    }

    return null;
  }

  @override
  Future<int?> length() async {
    if (_tryGetAssetResource(identifier: params.uri) case final PHAssetResource resource) {
      // This is a workaround to access file size in bytes. See
      // https://stackoverflow.com/questions/45110720/get-file-size-of-phasset-without-loading-in-the-resource.
      // Note that this may not be guaranteed to work in future versions.
      final ObjCObject? fileSize = resource.valueForKey('fileSize'.toNSString());

      if (fileSize != null) {
        return NSNumber.as(fileSize).intValue;
      }
    }

    return null;
  }

  @override
  Stream<Uint8List> openRead([int? start, int? end]) {
    if (start != null && start < 0) {
      return Stream.error(RangeError('`start` must be >= 0. start: $start'));
    } else if (end != null && end <= (start ?? 0)) {
      return Stream.error(
        RangeError(
          '`end` must be greater than 0 and greater than `start`. start: $start, end: $end',
        ),
      );
    }

    // TODO(bparrishMines): Remove pigeon implementation once
    // https://github.com/flutter/flutter/issues/181874 lands in stable. Thread
    // merging is optional on macOS, so the FFI implementation is not guaranteed
    // to work when it needs to switch to the platform thread from a native
    // callback. See https://github.com/flutter/flutter/issues/181874
    if (defaultTargetPlatform == TargetPlatform.macOS) {
      return _openReadWithPigeon(start, end);
    }

    return _openReadWithFFI(start, end);
  }

  @override
  Future<Uint8List> readAsBytes() {
    // TODO(bparrishMines): Remove pigeon implementation once
    // https://github.com/flutter/flutter/issues/181874 lands in stable. Thread
    // merging is optional on macOS, so the FFI implementation is not guaranteed
    // to work when it needs to switch to the platform thread from a native
    // callback.
    if (defaultTargetPlatform == TargetPlatform.macOS) {
      return _readBytesWithPigeon();
    }

    return _readBytesWithFFI();
  }

  @override
  Future<String> readAsString({Encoding encoding = utf8}) => encoding.decodeStream(openRead());

  @override
  Future<bool> canRead() => exists();

  @override
  Future<bool> exists() async => _tryGetAsset(identifier: params.uri) != null;

  @override
  Future<String?> name() async {
    if (_tryGetAssetResource(identifier: params.uri) case final PHAssetResource resource) {
      return resource.originalFilename.toDartString();
    }

    return null;
  }

  @override
  Future<bool> canWrite() async => false;

  @override
  Future<void> dispose() async {
    // Reference to the asset does not need to be released.
  }

  PHAsset? _tryGetAsset({required String identifier}) {
    final PHFetchResult result = PHAsset.fetchAssetsWithLocalIdentifiers(
      <String>[identifier].toNSArray(),
    );
    final ObjCObject? firstObject = result.firstObject;
    if (firstObject != null) {
      return PHAsset.as(firstObject);
    }

    return null;
  }

  PHAssetResource? _tryGetAssetResource({required String identifier}) {
    if (_tryGetAsset(identifier: identifier) case final PHAsset asset) {
      final NSArray resources = PHAssetResource.assetResourcesForAsset(asset);
      final ObjCObject? firstObject = resources.firstObject;

      if (firstObject != null) {
        return PHAssetResource.as(firstObject);
      }
    }

    return null;
  }

  Uint8List _extractBytesToUint8List(NSData data) {
    if (data.length == 0) {
      return Uint8List(0);
    }

    final Pointer<Uint8> uint8Pointer = data.bytes.cast<Uint8>();
    final Uint8List byteView = uint8Pointer.asTypedList(data.length);
    return Uint8List.fromList(byteView);
  }

  Future<Uint8List> _readBytesWithPigeon() {
    return AssetResourceReader().readBytes(params.uri);
  }

  Future<Uint8List> _readBytesWithFFI() {
    if (_tryGetAsset(identifier: params.uri) case final PHAsset asset) {
      final PHImageManager manager = PHImageManager.defaultManager();
      final PHImageRequestOptions options = PHImageRequestOptions.new$();
      options.isNetworkAccessAllowed = true;

      final bytesCompleter = Completer<Uint8List>();
      void resultHandler(
        NSData? imageData,
        NSString? dataUti,
        CGImagePropertyOrientation orientation,
        NSDictionary? info,
      ) {
        if (imageData != null) {
          final Uint8List bytes = _extractBytesToUint8List(imageData);
          runOnPlatformThread(() {
            bytesCompleter.complete(bytes);
          });
        } else {
          runOnPlatformThread(() {
            bytesCompleter.completeError(
              Exception('Failed to read bytes from asset with identifier: ${params.uri}'),
            );
          });
        }
      }

      manager.requestImageDataAndOrientationForAsset(
        asset,
        options: options,
        resultHandler:
            ObjCBlock_ffiVoid_NSData_NSString_CGImagePropertyOrientation_NSDictionary.listener(
              resultHandler,
            ),
      );
      return bytesCompleter.future;
    }

    throw Exception('Failed to read bytes from asset with identifier: ${params.uri}');
  }

  Stream<Uint8List> _openReadWithPigeon([int? start, int? end]) {
    final resourceReader = AssetResourceReader();

    final streamController = StreamController<Uint8List>();
    final filter = ByteRangeFilter(start: start ?? 0, end: end);

    final weakStream = WeakReference<StreamController<Uint8List>>(streamController);
    final delegate = AssetResourceReaderDelegate(
      onDataReceived: (_, Uint8List bytes) {
        final Uint8List inRangeBytes = filter.addBytes(bytes);
        if (inRangeBytes.isNotEmpty) {
          weakStream.target?.add(inRangeBytes);
        }
      },
      onCompletion: (_, String? error) {
        if (error != null) {
          weakStream.target?.addError(Exception(error));
        }

        weakStream.target?.close();
      },
    );

    resourceReader.openRead(params.uri, delegate).then((bool success) {
      if (!success) {
        streamController.addError(Exception('Failed to find asset with identifier: ${params.uri}'));
        streamController.close();
      }
    });

    return streamController.stream;
  }

  Stream<Uint8List> _openReadWithFFI([int? start, int? end]) {
    final PHAssetResource? resource = _tryGetAssetResource(identifier: params.uri);
    if (resource == null) {
      return Stream.error(Exception('Failed to find resource with identifier: ${params.uri}'));
    }

    final streamController = StreamController<Uint8List>();

    final filter = ByteRangeFilter(start: start ?? 0, end: end);

    void dataReceivedHandler(NSData data) {
      final Uint8List bytes = _extractBytesToUint8List(data);

      runOnPlatformThread(() {
        final Uint8List inRangeBytes = filter.addBytes(bytes);
        if (inRangeBytes.isNotEmpty) {
          streamController.add(inRangeBytes);
        }
      });
    }

    void completionHandler(NSError? error) {
      runOnPlatformThread(() {
        if (error != null) {
          streamController.addError(Exception(error.localizedDescription.toDartString()));
        }

        return streamController.close();
      });
    }

    PHAssetResourceManager.defaultManager().requestDataForAssetResource(
      resource,
      dataReceivedHandler: ObjCBlock_ffiVoid_NSData.blocking(dataReceivedHandler),
      completionHandler: ObjCBlock_ffiVoid_NSError.blocking(completionHandler),
    );

    return streamController.stream;
  }
}

/// Provides platform-specific features for
/// [SecurityScopedDarwinScopedStorageXFile].
mixin SecurityScopedDarwinScopedStorageXFileExtension
    implements PlatformScopedStorageXFileExtension, SecurityScopedResource {}

/// Provides platform-specific features for
/// [PhotoKitDarwinScopedStorageXFile].
mixin PhotoKitDarwinScopedStorageXFileExtension implements PlatformScopedStorageXFileExtension {}

// A wrapper is necessary because the `IOSink` returned from File.openWrite
// can't be casted to a `StreamSink<Uint8List>`.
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
