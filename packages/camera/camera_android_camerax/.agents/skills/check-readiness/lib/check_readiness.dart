// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:io';

import 'package:file/file.dart';
import 'package:file/local.dart';
import 'package:process/process.dart';

/// Checks if the environment is ready for new work.
class ReadinessChecker {
  /// Creates a new ReadinessChecker.
  ReadinessChecker({
    FileSystem? fileSystem,
    ProcessManager? processManager,
    void Function(Object?)? log,
  }) : _fileSystem = fileSystem ?? const LocalFileSystem(),
       _processManager = processManager ?? const LocalProcessManager(),
       _log = log ?? ((Object? msg) => stdout.writeln(msg));

  final FileSystem _fileSystem;
  final ProcessManager _processManager;
  final void Function(Object?) _log;

  /// Runs all readiness checks.
  ///
  /// Returns `true` if ready, `false` otherwise.
  Future<bool> checkReadiness(String workspaceRoot) async {
    _log('Checking if environment is ready for new work...');

    var isReady = true;

    if (!await _checkSymlinks(workspaceRoot)) {
      isReady = false;
    }
    if (!await _checkGitState(workspaceRoot)) {
      isReady = false;
    }
    if (!await _checkGitHooks(workspaceRoot)) {
      isReady = false;
    }

    final bool hasTools = await _checkFlutterAndDart();
    if (!hasTools) {
      isReady = false;
    } else {
      if (!await _checkDependencies(workspaceRoot)) {
        isReady = false;
      }
    }

    // Only emulator work needs the Android CLI, so a missing or old CLI is a
    // warning rather than a readiness failure.
    _log('6. Checking the Android CLI (needed only to run on an emulator)...');
    await _checkAndroidCli();

    if (isReady) {
      _log('Environment is fully ready!');
    }
    return isReady;
  }

  /// Checks that the Android CLI is on the PATH and is version 1.1 or newer.
  ///
  /// Version 1.1 added the `android install --install-options`,
  /// `android screen capture --device`, and `android input` commands that the
  /// run-on-emulator skill uses.
  ///
  /// Returns `true` if it is, `false` otherwise.
  Future<bool> checkAndroidCli() async {
    _log('Checking the Android CLI...');
    return _checkAndroidCli();
  }

  Future<bool> _checkAndroidCli() async {
    const installHint = 'Install it from https://developer.android.com/tools/agents.';
    if (!_processManager.canRun('android')) {
      _log("Warning: The Android CLI ('android') is not on the PATH. $installHint");
      return false;
    }
    final ProcessResult result;
    try {
      result = await _processManager.run(<String>['android', '--version']);
    } on ProcessException catch (e) {
      _log('Warning: Failed to run `android --version`. $installHint');
      _log(e.toString());
      return false;
    }
    // Search every line, since the CLI can print notices (e.g., that an update
    // is available) around the version.
    final RegExpMatch? match = RegExp(
      r'^(\d+)\.(\d+)\S*$',
      multiLine: true,
    ).firstMatch(result.stdout as String);
    if (result.exitCode != 0 || match == null) {
      _log('Warning: `android --version` did not print a version. $installHint');
      return false;
    }
    final String version = match.group(0)!;
    final int major = int.parse(match.group(1)!);
    final int minor = int.parse(match.group(2)!);
    if (major < 1 || (major == 1 && minor < 1)) {
      _log(
        'Warning: Android CLI $version is older than 1.1, which the '
        'run-on-emulator skill requires. Run `android update`.',
      );
      return false;
    }
    _log('Android CLI $version is installed.');
    return true;
  }

  Future<bool> _checkSymlinks(String workspaceRoot) async {
    _log('1. Checking skill symlinks...');
    final Directory agentsDir = _fileSystem.directory(
      _fileSystem.path.join(workspaceRoot, '.agents', 'skills'),
    );
    if (!agentsDir.existsSync()) {
      // If it doesn't exist, there are no broken symlinks.
      _log('All symlinks resolve correctly.');
      return true;
    }

    final brokenLinks = <String>[];
    await for (final FileSystemEntity entity in agentsDir.list(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is Link) {
        if (_fileSystem.typeSync(entity.path) == FileSystemEntityType.notFound) {
          brokenLinks.add(entity.path);
        }
      }
    }

    if (brokenLinks.isNotEmpty) {
      _log('Error: Found broken symlinks in .agents/skills:');
      brokenLinks.forEach(_log);
      return false;
    }

    _log('All symlinks resolve correctly.');
    return true;
  }

  Future<bool> _checkGitState(String workspaceRoot) async {
    _log('2. Checking git state...');
    final ProcessResult result;
    try {
      result = await _processManager.run(<String>[
        'git',
        'status',
        '--porcelain',
      ], workingDirectory: workspaceRoot);
    } on ProcessException catch (e) {
      _log('Error: Failed to run git status. Is git installed and on the PATH?');
      _log(e.toString());
      return false;
    }
    if (result.exitCode != 0) {
      _log('Error: Failed to run git status.');
      return false;
    }
    final String stdoutStr = (result.stdout as String).trim();
    if (stdoutStr.isNotEmpty) {
      _log(
        'Error: Git working directory is not clean. Please commit or stash your changes before starting new work.',
      );
      return false;
    }
    _log('Git working directory is clean.');
    return true;
  }

  Future<bool> _checkGitHooks(String workspaceRoot) async {
    _log('3. Checking Git hooks configuration...');
    final ProcessResult result;
    try {
      result = await _processManager.run(<String>[
        'git',
        'config',
        '--get',
        'core.hooksPath',
      ], workingDirectory: workspaceRoot);
    } on ProcessException catch (e) {
      _log('Error: Failed to check git config. Is git installed and on the PATH?');
      _log(e.toString());
      return false;
    }

    final String hooksPath = (result.stdout as String).trim();
    if (result.exitCode != 0 || !_fileSystem.path.equals(hooksPath, 'script/githooks')) {
      _log(
        'Error: Git hooks are not configured correctly (core.hooksPath is "$hooksPath", expected "script/githooks").',
      );
      final String? repoRoot = _findRepoRoot(workspaceRoot);
      final String githooksDir = repoRoot != null
          ? _fileSystem.path.join(repoRoot, 'script', 'githooks')
          : 'script/githooks';
      _log(
        'To install git hooks, run:\n'
        '  (cd $githooksDir && dart pub get && dart run bin/install_hooks.dart)',
      );
      return false;
    }

    _log('Git hooks are configured correctly.');
    return true;
  }

  Future<bool> _checkFlutterAndDart() async {
    _log('4. Checking Flutter and Dart...');
    if (!_processManager.canRun('flutter')) {
      _log("Error: 'flutter' is not on the PATH.");
      return false;
    }
    if (!_processManager.canRun('dart')) {
      _log("Error: 'dart' is not on the PATH.");
      return false;
    }
    _log('Flutter and Dart are on the PATH.');
    return true;
  }

  Future<bool> _checkDependencies(String workspaceRoot) async {
    _log('5. Checking dependencies in camera_android_camerax...');
    final ProcessResult result = await _processManager.run(<String>[
      'flutter',
      'pub',
      'get',
    ], workingDirectory: workspaceRoot);
    if (result.exitCode != 0) {
      _log('Error: Failed to resolve dependencies.');
      return false;
    }
    _log('Dependencies are resolved and ready.');
    return true;
  }

  String? _findRepoRoot(String startPath) {
    Directory dir = _fileSystem.directory(startPath);
    while (true) {
      final String gitPath = _fileSystem.path.join(dir.path, '.git');
      if (_fileSystem.typeSync(gitPath) != FileSystemEntityType.notFound) {
        return dir.path;
      }
      final Directory parent = dir.parent;
      if (parent.path == dir.path) {
        break;
      }
      dir = parent;
    }
    return null;
  }
}
