// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as path;

// This program enables testing of private interfaces in the material_ui
// package.
//
// Called from the `custom-test` CI action:
//   dart run tool/run_tests.dart
//
// See tool/test_private/README.md for more information.

final Directory packageDir = Directory(path.fromUri(Platform.script)).absolute.parent.parent;
final Directory privateTestsDir = Directory(path.join(packageDir.path, 'tool', 'test_private'));

void _usage() {
  print('Usage: dart run tool/run_tests.dart [--help] [--temp-dir=<temp_dir>]');
  print('''
    --help      Print a usage message.
    --temp-dir  A location where temporary files may be written. Defaults to a
                directory in the system temp folder. If a temp_dir is not
                specified, then the default temp_dir will be created, used, and
                removed automatically.
    ''');
}

Future<void> main(List<String> args) async {
  if (args.isNotEmpty && args.first == '--help') {
    _usage();
    exit(0);
  }

  Never errorExit(String message, {int exitCode = -1}) {
    stderr.write('Error: $message\n\n');
    _usage();
    exit(exitCode);
  }

  if (args.length > 2) {
    errorExit('Too many arguments.');
  }

  String? tempDirArg;
  if (args.isNotEmpty) {
    if (args[0].startsWith('--temp-dir')) {
      if (args[0].startsWith('--temp-dir=')) {
        tempDirArg = args[0].replaceFirst('--temp-dir=', '');
      } else {
        if (args.length < 2) {
          errorExit('Not enough arguments to --temp-dir');
        }
        tempDirArg = args[1];
      }
    } else {
      errorExit('Invalid arguments ${args.join(' ')}.');
    }
  }

  final Directory tempDir;
  var removeTempDir = false;
  if (tempDirArg == null || tempDirArg.isEmpty) {
    tempDir = Directory.systemTemp.createTempSync('material_ui_private_test.');
    removeTempDir = true;
  } else {
    tempDir = Directory(tempDirArg);
    if (!tempDir.existsSync()) {
      errorExit("Temporary directory $tempDirArg doesn't exist.");
    }
  }

  var success = true;
  var testCount = 0;
  try {
    await for (final TestCase testCase in getTestCases(tempDir)) {
      testCount++;
      stderr.writeln('Analyzing test case $testCase');
      if (!testCase.setUp()) {
        stderr.writeln('Unable to set up $testCase');
        success = false;
        break;
      }
      if (!await testCase.runAnalyzer()) {
        stderr.writeln('Test case $testCase failed analysis.');
        success = false;
        break;
      } else {
        stderr.writeln('Test case $testCase passed analysis.');
      }
      stderr.writeln('Running test case $testCase');
      if (!await testCase.runTests()) {
        stderr.writeln('Test case $testCase failed.');
        success = false;
        break;
      } else {
        stderr.writeln('Test case $testCase succeeded.');
      }
    }
    if (testCount == 0) {
      stderr.writeln('Error: No private test manifests found in ${privateTestsDir.path}.');
      success = false;
    }
  } finally {
    if (removeTempDir) {
      tempDir.deleteSync(recursive: true);
    }
  }
  exit(success ? 0 : 1);
}

File _makeAbsolute(File file, {required Directory workingDirectory}) {
  return File(path.join(workingDirectory.absolute.path, file.path));
}

Future<int> _runFlutter(List<String> args, {required Directory workingDirectory}) async {
  final executable = Platform.isWindows ? 'flutter.bat' : 'flutter';
  final Process process = await Process.start(
    executable,
    args,
    workingDirectory: workingDirectory.path,
  );
  await Future.wait(<Future<void>>[
    stdout.addStream(process.stdout),
    stderr.addStream(process.stderr),
  ]);
  return process.exitCode;
}

/// A test file entry in a private test manifest.
class TestEntry {
  /// Creates a test entry mapping [source] to [destination] in the temp dir.
  const TestEntry({required this.source, required this.destination});

  /// The source template file path relative to `tool/test_private/`.
  final File source;

  /// The destination path relative to the temporary workspace root.
  final String destination;
}

/// A test case representing a private test file that should be run.
///
/// It is loaded from a JSON manifest file that contains a list of dependencies
/// to copy and a list of test files to assemble into a temporary package.
class TestCase {
  TestCase.fromManifest(this.manifest, this.tmpdir) {
    _json = jsonDecode(manifest.readAsStringSync()) as Map<String, dynamic>;
    tmpdir.createSync(recursive: true);
    assert(tmpdir.existsSync());
  }

  final File manifest;
  final Directory tmpdir;

  Map<String, dynamic> _json = <String, dynamic>{};

  Iterable<File> _getFileList(String name) sync* {
    final entries = _json[name] as List<dynamic>?;
    if (entries == null) {
      return;
    }
    for (final Object? entry in entries) {
      final fileName = entry! as String;
      yield File(path.joinAll(fileName.split('/')));
    }
  }

  Iterable<File> get dependencies => _getFileList('deps');
  Iterable<File> get testDependencies => _getFileList('test_deps');

  Iterable<TestEntry> get tests sync* {
    for (final Object? entry in _json['tests'] as List<dynamic>) {
      if (entry is String) {
        final file = File(path.joinAll(entry.split('/')));
        yield TestEntry(
          source: file,
          destination: path.join('lib', path.basenameWithoutExtension(file.path)),
        );
      } else if (entry is Map<String, dynamic>) {
        final source = entry['source'] as String;
        final destination = entry['destination'] as String;
        yield TestEntry(
          source: File(path.joinAll(source.split('/'))),
          destination: path.joinAll(destination.split('/')),
        );
      } else {
        throw FormatException('Invalid test entry in ${manifest.path}: $entry');
      }
    }
  }

  bool setUp() {
    for (final File file in dependencies) {
      try {
        final destDir = Directory(path.join(tmpdir.absolute.path, file.parent.path));
        destDir.createSync(recursive: true);
        final File absFile = _makeAbsolute(file, workingDirectory: packageDir);
        final String destination = path.join(tmpdir.absolute.path, file.path);
        absFile.copySync(destination);
      } on FileSystemException catch (e) {
        stderr.writeln('Problem copying manifest dep file ${file.path} to ${tmpdir.path}: $e');
        return false;
      }
    }
    for (final File file in testDependencies) {
      try {
        final destDir = Directory(path.join(tmpdir.absolute.path, 'lib', file.parent.path));
        destDir.createSync(recursive: true);
        final File absFile = _makeAbsolute(file, workingDirectory: packageDir);
        final String destination = path.join(tmpdir.absolute.path, 'lib', file.path);
        absFile.copySync(destination);
      } on FileSystemException catch (e) {
        stderr.writeln('Problem copying manifest test_dep file ${file.path} to ${tmpdir.path}: $e');
        return false;
      }
    }
    for (final TestEntry test in tests) {
      final String destination = path.join(tmpdir.absolute.path, test.destination);
      try {
        Directory(path.dirname(destination)).createSync(recursive: true);
        final File absFile = _makeAbsolute(test.source, workingDirectory: privateTestsDir);
        absFile.copySync(destination);
      } on FileSystemException catch (e) {
        stderr.writeln('Problem copying test ${test.source.path} to $destination: $e');
        return false;
      }
    }

    final String pubspecPath = path.join(tmpdir.absolute.path, 'pubspec.yaml');
    File(pubspecPath).writeAsStringSync('''
name: ${path.basenameWithoutExtension(manifest.path)}
publish_to: none

environment:
  sdk: ^3.13.0

dependencies:
  flutter:
    sdk: flutter
  flutter_test:
    sdk: flutter
  material_ui:
    path: ${packageDir.path}
''');

    final analysisOptionsUri = path
        .toUri(path.join(packageDir.path, 'analysis_options.yaml'))
        .toString();
    File(path.join(tmpdir.absolute.path, 'analysis_options.yaml')).writeAsStringSync(
      'include: $analysisOptionsUri\n'
      'linter:\n'
      '  rules:\n'
      // The code does wonky things with the part-of directive that cause false positives.
      '    unreachable_from_main: false\n',
    );

    return true;
  }

  Future<bool> runAnalyzer() async {
    final int exitCode = await _runFlutter(const <String>[
      'analyze',
      '--current-package',
      '--pub',
      '--congratulate',
      '.',
    ], workingDirectory: tmpdir.absolute);
    return exitCode == 0;
  }

  Future<bool> runTests() async {
    for (final TestEntry test in tests) {
      final int exitCode = await _runFlutter(<String>[
        'test',
        test.destination,
      ], workingDirectory: tmpdir.absolute);
      if (exitCode != 0) {
        return false;
      }
    }
    return true;
  }

  @override
  String toString() {
    return path.basenameWithoutExtension(manifest.path);
  }
}

Stream<TestCase> getTestCases(Directory tmpdir) async* {
  await for (final FileSystemEntity entity in privateTestsDir.list(recursive: true)) {
    if (path.split(entity.path).any((String element) => element.startsWith('.'))) {
      // Skip hidden files, directories, and the files inside them.
      continue;
    }
    if (entity is File && path.basename(entity.path).endsWith('_test.json')) {
      print('Found manifest ${entity.path}');
      final testTmpDir = Directory(
        path.join(tmpdir.absolute.path, path.basenameWithoutExtension(entity.path)),
      );
      yield TestCase.fromManifest(entity, testTmpDir);
    }
  }
}
