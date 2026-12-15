// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:pigeon/pigeon.dart';

import 'flutter_utils.dart';
import 'native_project_runners.dart';
import 'process_utils.dart';

/// Generates, builds, and runs the C++ native interop conformance tests.
Future<int> runCppNativeInteropTests({bool ciMode = false}) async {
  const plugin = 'platform_tests/test_plugin';
  final String output = p.absolute(plugin, 'build', 'cpp_native_interop');
  final String fixtures = p.absolute(plugin, 'test', 'cpp_native_interop');
  Directory(output).createSync(recursive: true);
  int result = await runFlutterCommand(plugin, 'pub', <String>['get']);
  if (result != 0) {
    return result;
  }
  for (final (input, name, namespace) in <(String, String, String)>[
    ('cpp_native_interop_tests', 'messages', 'cpp_test'),
    ('cpp_native_interop_sync_tests', 'sync_messages', 'cpp_sync_test'),
  ]) {
    result = await Pigeon.runWithOptions(
      PigeonOptions(
        input: 'pigeons/$input.dart',
        appDirectory: plugin,
        configDirectory: output,
        dartPackageName: 'test_plugin',
        dartOut: p.join(output, '$name.dart'),
        dartOptions: const DartOptions(ignoreLints: false),
        cppHeaderOut: p.join(output, '$name.h'),
        cppSourceOut: p.join(output, '$name.cpp'),
        cppOptions: CppOptions(
          namespace: namespace,
          useFfi: true,
          ffiLibraryName: 'pigeon_cpp_test',
        ),
      ),
    );
    if (result != 0) {
      return result;
    }
  }
  File(p.join(fixtures, 'runtime_test.dart.tmpl')).copySync(p.join(output, 'runtime_test.dart'));
  final generatedDart = <String>[
    for (final name in <String>['messages', 'sync_messages'])
      for (final suffix in <String>['.dart', '.native_interop.dart', '.cpp_ffi.dart'])
        p.join(output, '$name$suffix'),
    p.join(output, 'runtime_test.dart'),
    for (final input in <String>['cpp_native_interop_tests', 'cpp_native_interop_sync_tests'])
      p.join(output, 'tool', 'pigeon', '${input}_cpp_ffigen_config.dart'),
  ];
  for (final arguments in <List<String>>[
    <String>['format', ...generatedDart],
    <String>['analyze', ...generatedDart],
  ]) {
    result = await runProcess(Platform.resolvedExecutable, arguments, logFailure: true);
    if (result != 0) {
      return result;
    }
  }

  // Resolve the SDK selected by Flutter pub, including when Dart is on a
  // different PATH. Linux SDK archives do not contain the common C++ wrapper.
  final File configFile = File(p.join(plugin, '.dart_tool', 'package_config.json')).absolute;
  final config = jsonDecode(configFile.readAsStringSync()) as Map<String, dynamic>;
  final Map<String, dynamic> flutterPackage = (config['packages'] as List<dynamic>)
      .cast<Map<String, dynamic>>()
      .singleWhere((Map<String, dynamic> package) => package['name'] == 'flutter');
  final String sdk = p.normalize(
    p.join(configFile.uri.resolve(flutterPackage['rootUri'] as String).toFilePath(), '..', '..'),
  );
  String wrapper = p.join(
    sdk,
    'bin',
    'cache',
    'artifacts',
    'engine',
    'windows-x64',
    'cpp_client_wrapper',
  );
  if (!Directory(wrapper).existsSync()) {
    wrapper = p.join(
      sdk,
      'engine',
      'src',
      'flutter',
      'shell',
      'platform',
      'common',
      'client_wrapper',
    );
  }
  if (!Directory(wrapper).existsSync()) {
    final version =
        jsonDecode(File(p.join(sdk, 'bin', 'cache', 'flutter.version.json')).readAsStringSync())
            as Map<String, dynamic>;
    final revision = version['frameworkRevision'] as String;
    final String checkout = p.join(output, 'flutter');
    Directory(checkout).createSync(recursive: true);
    const wrapperPath = 'engine/src/flutter/shell/platform/common/client_wrapper';
    for (final arguments in <List<String>>[
      <String>['init'],
      <String>['sparse-checkout', 'set', wrapperPath],
      <String>[
        'fetch',
        '--depth=1',
        '--filter=blob:none',
        'https://github.com/flutter/flutter.git',
        revision,
      ],
      <String>['checkout', '--detach', 'FETCH_HEAD'],
    ]) {
      result = await runProcess('git', arguments, workingDirectory: checkout, logFailure: true);
      if (result != 0) {
        return result;
      }
    }
    wrapper = p.join(checkout, wrapperPath);
  }

  for (final configuration in <String>['Debug', 'Release']) {
    final String build = p.join(output, configuration);
    final String binaries = p.join(build, 'bin');
    for (final arguments in <List<String>>[
      <String>[
        '-S',
        fixtures,
        '-B',
        build,
        '-DPIGEON_GENERATED_DIR=${output.replaceAll(r'\', '/')}',
        '-DFLUTTER_CPP_WRAPPER_DIR=${wrapper.replaceAll(r'\', '/')}',
        '-DCMAKE_BUILD_TYPE=$configuration',
      ],
      <String>['--build', build, '--config', configuration],
    ]) {
      result = await runProcess('cmake', arguments, logFailure: true);
      if (result != 0) {
        return result;
      }
    }
    result = await runProcess('ctest', <String>[
      '--test-dir',
      build,
      '-C',
      configuration,
      '--output-on-failure',
    ], logFailure: true);
    if (result != 0) {
      return result;
    }
    result = await runProcess(
      getFlutterCommand(),
      <String>['test', 'build/cpp_native_interop/runtime_test.dart'],
      workingDirectory: plugin,
      runInShell: Platform.isWindows,
      environment: <String, String>{
        if (Platform.isWindows)
          'PATH': '$binaries;${Platform.environment['PATH'] ?? ''}'
        else
          'LD_LIBRARY_PATH': '$binaries:${Platform.environment['LD_LIBRARY_PATH'] ?? ''}',
      },
      logFailure: true,
    );
    if (result != 0) {
      return result;
    }
  }
  return 0;
}
