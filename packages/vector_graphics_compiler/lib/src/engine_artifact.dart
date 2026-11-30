// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:ffi' show Abi;
import 'dart:io';

import 'package:cli_util/cli_util.dart' as cli_util;
import 'package:path/path.dart' as p;

/// Returns the engine-artifact subpath (`<platform-dir>/<file>`) for [abi],
/// or `null` if the host is unsupported.
String? engineArtifactSubpath({
  required String windowsFile,
  required String macOSFile,
  required String linuxFile,
  required Abi abi,
}) {
  return switch (abi) {
    Abi.windowsX64 || Abi.windowsArm64 => 'windows-x64/$windowsFile',
    Abi.macosX64 || Abi.macosArm64 => 'darwin-x64/$macOSFile',
    Abi.linuxX64 => 'linux-x64/$linuxFile',
    Abi.linuxArm64 => 'linux-arm64/$linuxFile',
    _ => null,
  };
}

/// Resolves the Flutter artifact cache root directory (`<flutter>/bin/cache`),
/// or `null` if it cannot be located.
///
/// Checks [resolvedExecutable] (defaulting to [Platform.resolvedExecutable])
/// when running under `flutter_tester`, then checks `package:cli_util`'s
/// [cli_util.sdkPath], and finally falls back to [cli_util.flutterExecutable]
/// (resolving symlinks) so standalone AOT-compiled executables (`dart install`
/// / `dart compile exe`) still locate the Flutter artifact cache when a
/// standalone Dart SDK precedes `flutter` on `PATH`.
Directory? resolveFlutterCacheRoot({String? resolvedExecutable, String? dartSdkPath}) {
  final String executable = resolvedExecutable ?? Platform.resolvedExecutable;
  if (p.basenameWithoutExtension(executable) == 'flutter_tester') {
    return File(executable).parent.parent.parent.parent;
  }

  final String? sdk = dartSdkPath ?? cli_util.sdkPath;
  if (sdk != null) {
    final Directory candidate = Directory(sdk).parent;
    if (_isFlutterCacheDir(candidate)) {
      return candidate;
    }
  }

  final String? flutterExecutable = cli_util.flutterExecutable;
  if (flutterExecutable != null) {
    String resolvedFlutter = flutterExecutable;
    try {
      resolvedFlutter = File(flutterExecutable).resolveSymbolicLinksSync();
    } on FileSystemException {
      // Fall back to the unresolved path if symlink resolution fails.
    }
    final candidate = Directory(p.join(p.dirname(resolvedFlutter), 'cache'));
    if (_hasEngineArtifacts(candidate) || candidate.existsSync()) {
      return candidate;
    }
  }

  return null;
}

bool _isFlutterCacheDir(Directory candidate) {
  return _hasEngineArtifacts(candidate) ||
      (p.basename(candidate.path) == 'cache' && p.basename(candidate.parent.path) == 'bin');
}

bool _hasEngineArtifacts(Directory cacheRoot) {
  return Directory(p.join(cacheRoot.path, 'artifacts', 'engine')).existsSync();
}
