// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:args/command_runner.dart';
import 'package:file/file.dart';
import 'package:file/memory.dart';
import 'package:flutter_plugin_tools/src/common/core.dart';
import 'package:flutter_plugin_tools/src/common/plugin_utils.dart';
import 'package:flutter_plugin_tools/src/dart_test_command.dart';
import 'package:git/git.dart';
import 'package:platform/platform.dart';
import 'package:test/test.dart';

import 'mocks.dart';
import 'util.dart';

void main() {
  group('TestCommand', () {
    late NativePlatform mockPlatform;
    late Directory packagesDir;
    late CommandRunner<void> runner;
    late RecordingProcessRunner processRunner;
    late RecordingProcessRunner gitProcessRunner;

    setUp(() {
      mockPlatform = createMockPlatform();
      final GitDir gitDir;
      (:packagesDir, :processRunner, :gitProcessRunner, :gitDir) = configureBaseCommandMocks(
        platform: mockPlatform,
      );
      final command = DartTestCommand(
        packagesDir,
        processRunner: processRunner,
        platform: mockPlatform,
        gitDir: gitDir,
      );

      runner = CommandRunner<void>('test_test', 'Test for $DartTestCommand');
      runner.addCommand(command);
    });

    test('legacy "test" name still works', () async {
      final RepositoryPackage plugin = createFakePlugin(
        'a_plugin',
        packagesDir,
        extraFiles: <String>['test/a_test.dart'],
      );

      await runCapturingPrint(runner, <String>['test']);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
          ], plugin.path),
        ]),
      );
    });

    test('runs flutter test on each plugin', () async {
      final RepositoryPackage plugin1 = createFakePlugin(
        'plugin1',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
      );
      final RepositoryPackage plugin2 = createFakePlugin(
        'plugin2',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
      );

      await runCapturingPrint(runner, <String>['dart-test']);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
          ], plugin1.path),
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
          ], plugin2.path),
        ]),
      );
    });

    test('runs flutter test on Flutter package example tests', () async {
      final RepositoryPackage plugin = createFakePlugin(
        'a_plugin',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart', 'example/test/an_example_test.dart'],
      );

      await runCapturingPrint(runner, <String>['dart-test']);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
          ], plugin.path),
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
          ], getExampleDir(plugin).path),
        ]),
      );
    });

    test('fails when Flutter tests fail', () async {
      createFakePlugin('plugin1', packagesDir, extraFiles: <String>['test/empty_test.dart']);
      createFakePlugin('plugin2', packagesDir, extraFiles: <String>['test/empty_test.dart']);

      processRunner.mockProcessesForExecutable[getFlutterCommand(mockPlatform)] = <FakeProcessInfo>[
        FakeProcessInfo(MockProcess(exitCode: 1), <String>['dart-test']), // plugin 1 test
        FakeProcessInfo(MockProcess(), <String>['dart-test']), // plugin 2 test
      ];

      Error? commandError;
      final List<String> output = await runCapturingPrint(
        runner,
        <String>['dart-test'],
        errorHandler: (Error e) {
          commandError = e;
        },
      );

      expect(commandError, isA<ToolExit>());
      expect(
        output,
        containsAllInOrder(<Matcher>[
          contains('The following packages had errors:'),
          contains('  plugin1'),
        ]),
      );
    });

    test('skips testing plugins without test directory', () async {
      createFakePlugin('plugin1', packagesDir);
      final RepositoryPackage plugin2 = createFakePlugin(
        'plugin2',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
      );

      await runCapturingPrint(runner, <String>['dart-test']);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
          ], plugin2.path),
        ]),
      );
    });

    test('runs dart run test on non-Flutter packages', () async {
      final RepositoryPackage plugin = createFakePlugin(
        'a',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
      );
      final RepositoryPackage package = createFakePackage(
        'b',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
      );

      await runCapturingPrint(runner, <String>['dart-test', '--enable-experiment=exp1']);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
            '--enable-experiment=exp1',
          ], plugin.path),
          ProcessCall('dart', const <String>['pub', 'get'], package.path),
          ProcessCall('dart', const <String>[
            'run',
            '--enable-experiment=exp1',
            'test',
          ], package.path),
        ]),
      );
    });

    test('runs dart run test on non-Flutter package examples', () async {
      final RepositoryPackage package = createFakePackage(
        'a_package',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart', 'example/test/an_example_test.dart'],
      );

      await runCapturingPrint(runner, <String>['dart-test']);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall('dart', const <String>['pub', 'get'], package.path),
          ProcessCall('dart', const <String>['run', 'test'], package.path),
          ProcessCall('dart', const <String>['pub', 'get'], getExampleDir(package).path),
          ProcessCall('dart', const <String>['run', 'test'], getExampleDir(package).path),
        ]),
      );
    });

    test('fails when getting non-Flutter package dependencies fails', () async {
      createFakePackage('a_package', packagesDir, extraFiles: <String>['test/empty_test.dart']);

      processRunner.mockProcessesForExecutable['dart'] = <FakeProcessInfo>[
        FakeProcessInfo(MockProcess(exitCode: 1), <String>['pub', 'get']),
      ];

      Error? commandError;
      final List<String> output = await runCapturingPrint(
        runner,
        <String>['dart-test'],
        errorHandler: (Error e) {
          commandError = e;
        },
      );

      expect(commandError, isA<ToolExit>());
      expect(
        output,
        containsAllInOrder(<Matcher>[
          contains('Unable to fetch dependencies'),
          contains('The following packages had errors:'),
          contains('  a_package'),
        ]),
      );
    });

    test('fails when non-Flutter tests fail', () async {
      createFakePackage('a_package', packagesDir, extraFiles: <String>['test/empty_test.dart']);

      processRunner.mockProcessesForExecutable['dart'] = <FakeProcessInfo>[
        FakeProcessInfo(MockProcess(), <String>['pub', 'get']),
        FakeProcessInfo(MockProcess(exitCode: 1), <String>['run']), // run test
      ];

      Error? commandError;
      final List<String> output = await runCapturingPrint(
        runner,
        <String>['dart-test'],
        errorHandler: (Error e) {
          commandError = e;
        },
      );

      expect(commandError, isA<ToolExit>());
      expect(
        output,
        containsAllInOrder(<Matcher>[
          contains('The following packages had errors:'),
          contains('  a_package'),
        ]),
      );
    });

    test('converts --platform=vm to no argument for flutter test', () async {
      final RepositoryPackage plugin = createFakePlugin(
        'some_plugin',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
      );

      await runCapturingPrint(runner, <String>['dart-test', '--platform=vm']);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
          ], plugin.path),
        ]),
      );
    });

    test('throws for an unrecognized test_on type', () async {
      final RepositoryPackage package = createFakePackage(
        'a_package',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
      );
      package.directory.childFile('dart_test.yaml').writeAsStringSync('''
test_on: unknown
''');

      Error? commandError;
      final List<String> output = await runCapturingPrint(
        runner,
        <String>['dart-test', '--platform=vm'],
        errorHandler: (Error e) {
          commandError = e;
        },
      );

      expect(commandError, isA<ToolExit>());

      expect(
        output,
        containsAllInOrder(<Matcher>[
          contains(
            'Unknown "test_on" value: "unknown"\n'
            "If this value needs to be supported for this package's "
            'tests, please update the repository tooling to support more '
            'test_on modes.',
          ),
        ]),
      );
    });

    test('throws for an valid but complex test_on directive', () async {
      final RepositoryPackage package = createFakePackage(
        'a_package',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
      );
      package.directory.childFile('dart_test.yaml').writeAsStringSync('''
test_on: vm && browser
''');

      Error? commandError;
      final List<String> output = await runCapturingPrint(
        runner,
        <String>['dart-test', '--platform=vm'],
        errorHandler: (Error e) {
          commandError = e;
        },
      );

      expect(commandError, isA<ToolExit>());

      expect(
        output,
        containsAllInOrder(<Matcher>[
          contains(
            'Unknown "test_on" value: "vm && browser"\n'
            "If this value needs to be supported for this package's "
            'tests, please update the repository tooling to support more '
            'test_on modes.',
          ),
        ]),
      );
    });

    test('runs in Chrome when requested for Flutter package', () async {
      final RepositoryPackage package = createFakePackage(
        'a_package',
        packagesDir,
        isFlutter: true,
        extraFiles: <String>['test/empty_test.dart'],
      );

      await runCapturingPrint(runner, <String>['dart-test', '--platform=chrome']);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
            '--platform=chrome',
          ], package.path),
        ]),
      );
    });

    test('runs in Chrome (wasm) when requested for Flutter package', () async {
      final RepositoryPackage package = createFakePackage(
        'a_package',
        packagesDir,
        isFlutter: true,
        extraFiles: <String>['test/empty_test.dart'],
      );

      await runCapturingPrint(runner, <String>['dart-test', '--platform=chrome', '--wasm']);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
            '--platform=chrome',
            '--wasm',
          ], package.path),
        ]),
      );
    });

    test('runs in Chrome by default for Flutter plugins that implement web', () async {
      final RepositoryPackage plugin = createFakePlugin(
        'some_plugin_web',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
        platformSupport: <String, PlatformDetails>{
          platformWeb: const PlatformDetails(PlatformSupport.inline),
        },
      );

      await runCapturingPrint(runner, <String>['dart-test']);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
            '--platform=chrome',
          ], plugin.path),
        ]),
      );
    });

    test('runs in Chrome when requested for Flutter plugins that implement web', () async {
      final RepositoryPackage plugin = createFakePlugin(
        'some_plugin_web',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
        platformSupport: <String, PlatformDetails>{
          platformWeb: const PlatformDetails(PlatformSupport.inline),
        },
      );

      await runCapturingPrint(runner, <String>['dart-test', '--platform=chrome']);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
            '--platform=chrome',
          ], plugin.path),
        ]),
      );
    });

    test('runs in Chrome when requested for Flutter plugin that endorse web', () async {
      final RepositoryPackage plugin = createFakePlugin(
        'plugin',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
        platformSupport: <String, PlatformDetails>{
          platformWeb: const PlatformDetails(PlatformSupport.federated),
        },
      );

      await runCapturingPrint(runner, <String>['dart-test', '--platform=chrome']);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
            '--platform=chrome',
          ], plugin.path),
        ]),
      );
    });

    test('skips running non-web plugins in browser mode', () async {
      createFakePlugin('non_web_plugin', packagesDir, extraFiles: <String>['test/empty_test.dart']);

      final List<String> output = await runCapturingPrint(runner, <String>[
        'dart-test',
        '--platform=chrome',
      ]);

      expect(
        output,
        containsAllInOrder(<Matcher>[contains("Non-web plugin tests don't need web testing.")]),
      );
      expect(processRunner.recordedCalls, orderedEquals(<ProcessCall>[]));
    });

    test('skips running web plugins in explicit vm mode', () async {
      createFakePlugin(
        'some_plugin_web',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
        platformSupport: <String, PlatformDetails>{
          platformWeb: const PlatformDetails(PlatformSupport.inline),
        },
      );

      final List<String> output = await runCapturingPrint(runner, <String>[
        'dart-test',
        '--platform=vm',
      ]);

      expect(
        output,
        containsAllInOrder(<Matcher>[contains("Web plugin tests don't need vm testing.")]),
      );
      expect(processRunner.recordedCalls, orderedEquals(<ProcessCall>[]));
    });

    test('does not skip for plugins that endorse web', () async {
      final RepositoryPackage plugin = createFakePlugin(
        'some_plugin',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
        platformSupport: <String, PlatformDetails>{
          platformWeb: const PlatformDetails(PlatformSupport.federated),
          platformAndroid: const PlatformDetails(PlatformSupport.federated),
        },
      );

      await runCapturingPrint(runner, <String>['dart-test', '--platform=chrome']);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
            '--platform=chrome',
          ], plugin.path),
        ]),
      );
    });

    test('runs in Chrome when requested for Dart package', () async {
      final RepositoryPackage package = createFakePackage(
        'package',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
      );

      await runCapturingPrint(runner, <String>['dart-test', '--platform=chrome']);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall('dart', const <String>['pub', 'get'], package.path),
          ProcessCall('dart', const <String>['run', 'test', '--platform=chrome'], package.path),
        ]),
      );
    });

    test('runs in Chrome (wasm) when requested for Dart package', () async {
      final RepositoryPackage package = createFakePackage(
        'package',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
      );

      await runCapturingPrint(runner, <String>['dart-test', '--platform=chrome', '--wasm']);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall('dart', const <String>['pub', 'get'], package.path),
          ProcessCall('dart', const <String>[
            'run',
            'test',
            '--platform=chrome',
            '--compiler=dart2wasm',
          ], package.path),
        ]),
      );
    });

    test('skips running in browser mode if package opts out', () async {
      final RepositoryPackage package = createFakePackage(
        'a_package',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
      );
      package.directory.childFile('dart_test.yaml').writeAsStringSync('''
test_on: vm
''');

      final List<String> output = await runCapturingPrint(runner, <String>[
        'dart-test',
        '--platform=chrome',
      ]);

      expect(
        output,
        containsAllInOrder(<Matcher>[contains('Package has opted out of non-vm testing.')]),
      );
      expect(processRunner.recordedCalls, orderedEquals(<ProcessCall>[]));
    });

    test('skips browser testing regardless of the exact yaml formatting', () async {
      final RepositoryPackage package = createFakePackage(
        'a_package',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
      );
      package.directory.childFile('dart_test.yaml').writeAsStringSync('''
test_on: "vm"
''');

      final List<String> output = await runCapturingPrint(runner, <String>[
        'dart-test',
        '--platform=chrome',
      ]);

      expect(
        output,
        containsAllInOrder(<Matcher>[contains('Package has opted out of non-vm testing.')]),
      );
      expect(processRunner.recordedCalls, orderedEquals(<ProcessCall>[]));
    });

    test('does not skip running vm in vm mode', () async {
      final RepositoryPackage package = createFakePackage(
        'a_package',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
      );
      package.directory.childFile('dart_test.yaml').writeAsStringSync('''
test_on: vm
''');

      final List<String> output = await runCapturingPrint(runner, <String>[
        'dart-test',
        '--platform=vm',
      ]);

      expect(output, isNot(containsAllInOrder(<Matcher>[contains('Package has opted out')])));
      expect(processRunner.recordedCalls, isNotEmpty);
    });

    test('skips running in vm mode if package opts out', () async {
      final RepositoryPackage package = createFakePackage(
        'a_package',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
      );
      package.directory.childFile('dart_test.yaml').writeAsStringSync('''
test_on: browser
''');

      final List<String> output = await runCapturingPrint(runner, <String>[
        'dart-test',
        '--platform=vm',
      ]);

      expect(
        output,
        containsAllInOrder(<Matcher>[contains('Package has opted out of vm testing.')]),
      );
      expect(processRunner.recordedCalls, orderedEquals(<ProcessCall>[]));
    });

    test('does not skip running browser in browser mode', () async {
      final RepositoryPackage package = createFakePackage(
        'a_package',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
      );
      package.directory.childFile('dart_test.yaml').writeAsStringSync('''
test_on: browser
''');

      final List<String> output = await runCapturingPrint(runner, <String>[
        'dart-test',
        '--platform=browser',
      ]);

      expect(output, isNot(containsAllInOrder(<Matcher>[contains('Package has opted out')])));
      expect(processRunner.recordedCalls, isNotEmpty);
    });

    test('tries to run for a test_on that the tool does not recognize', () async {
      final RepositoryPackage package = createFakePackage(
        'a_package',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
      );
      package.directory.childFile('dart_test.yaml').writeAsStringSync('''
test_on: !vm && firefox
''');

      await runCapturingPrint(runner, <String>['dart-test']);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall('dart', const <String>['pub', 'get'], package.path),
          ProcessCall('dart', const <String>['run', 'test'], package.path),
        ]),
      );
    });

    test('enable-experiment flag', () async {
      final RepositoryPackage plugin = createFakePlugin(
        'a',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
      );
      final RepositoryPackage package = createFakePackage(
        'b',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
      );

      await runCapturingPrint(runner, <String>['dart-test', '--enable-experiment=exp1']);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
            '--enable-experiment=exp1',
          ], plugin.path),
          ProcessCall('dart', const <String>['pub', 'get'], package.path),
          ProcessCall('dart', const <String>[
            'run',
            '--enable-experiment=exp1',
            'test',
          ], package.path),
        ]),
      );
    });

    test('skips packages where no tests match tag (exit code 79)', () async {
      createFakePlugin('plugin1', packagesDir, extraFiles: <String>['test/empty_test.dart']);
      createFakePlugin('plugin2', packagesDir, extraFiles: <String>['test/empty_test.dart']);

      processRunner.mockProcessesForExecutable[getFlutterCommand(mockPlatform)] = <FakeProcessInfo>[
        FakeProcessInfo(MockProcess(exitCode: 79), <String>[
          'test',
        ]), // plugin 1 has no matching tests
        FakeProcessInfo(MockProcess(), <String>['test']), // plugin 2 test passes
      ];

      final File configFile = packagesDir.fileSystem.file('config.yaml');
      configFile.writeAsStringSync('''
plugin1: reduced-web-test-set
plugin2: reduced-web-test-set
''');

      final List<String> output = await runCapturingPrint(runner, <String>[
        'dart-test',
        '--package-tags=${configFile.path}',
      ]);

      expect(
        output,
        containsAllInOrder(<Matcher>[
          contains('SKIPPING: No tests match the requested tag selector.'),
          contains('plugin1 - skipped'),
          contains('plugin2 - ran'),
        ]),
      );
    });

    test('package-tags flag applies tags only to matching packages', () async {
      final RepositoryPackage pluginA = createFakePlugin(
        'a',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart', 'example/test/empty_test.dart'],
      );
      final RepositoryPackage packageB = createFakePackage(
        'b',
        packagesDir,
        extraFiles: <String>['test/empty_test.dart'],
      );

      final File configFile = packagesDir.fileSystem.file('config.yaml');
      configFile.writeAsStringSync('''
a: reduced-web-test-set
''');

      await runCapturingPrint(runner, <String>['dart-test', '--package-tags=${configFile.path}']);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
            '--tags=reduced-web-test-set',
          ], pluginA.path),
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
            '--tags=reduced-web-test-set',
          ], getExampleDir(pluginA).path),
          ProcessCall('dart', const <String>['pub', 'get'], packageB.path),
          ProcessCall('dart', const <String>['run', 'test'], packageB.path),
        ]),
      );
    });

    test('package-tags flag matches packages when the repository directory is '
        'named "packages"', () async {
      // CI checks the repository out into a directory named "packages", so
      // package paths look like .../packages/packages/<package>.
      final fileSystem = MemoryFileSystem();
      fileSystem.currentDirectory = fileSystem.directory('/b/packages')
        ..createSync(recursive: true);
      final Directory nestedPackagesDir = createPackagesDirectory(fileSystem);
      final nestedProcessRunner = RecordingProcessRunner();
      final nestedRunner = CommandRunner<void>('test_test', 'Test for $DartTestCommand');
      nestedRunner.addCommand(
        DartTestCommand(
          nestedPackagesDir,
          processRunner: nestedProcessRunner,
          platform: mockPlatform,
          gitDir: createForwardingMockGitDir(
            packagesDir: nestedPackagesDir,
            processRunner: RecordingProcessRunner(),
          ),
        ),
      );

      final RepositoryPackage package = createFakePackage(
        'a',
        nestedPackagesDir,
        isFlutter: true,
        extraFiles: <String>['test/empty_test.dart', 'example/test/empty_test.dart'],
      );
      final RepositoryPackage nestedApp = createFakePackage(
        'nested_app',
        package.directory.childDirectory('test_apps'),
        isFlutter: true,
        examples: <String>[],
        extraFiles: <String>['test/empty_test.dart'],
      );

      final File configFile = fileSystem.file('/config.yaml');
      configFile.writeAsStringSync('''
a: reduced-web-test-set
''');

      await runCapturingPrint(nestedRunner, <String>[
        'dart-test',
        '--package-tags=${configFile.path}',
      ]);

      expect(
        nestedProcessRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
            '--tags=reduced-web-test-set',
          ], package.path),
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
            '--tags=reduced-web-test-set',
          ], getExampleDir(package).path),
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
            '--tags=reduced-web-test-set',
          ], nestedApp.path),
        ]),
      );
    });

    test('package-tags flag fails if configuration file does not exist', () async {
      createFakePlugin('a', packagesDir, extraFiles: <String>['test/empty_test.dart']);

      Error? commandError;
      final List<String> output = await runCapturingPrint(runner, <String>[
        'dart-test',
        '--package-tags=non_existent_file.yaml',
      ], errorHandler: (Error e) => commandError = e);

      expect(commandError, isA<ToolExit>());
      expect(
        output,
        containsAllInOrder(<Matcher>[
          contains('The package tags file "non_existent_file.yaml" does not exist.'),
        ]),
      );
    });

    test('package-tags flag fails if configuration file is not a YAML map', () async {
      createFakePlugin('a', packagesDir, extraFiles: <String>['test/empty_test.dart']);
      final File configFile = packagesDir.fileSystem.file('invalid.yaml');
      configFile.writeAsStringSync('- item1\n- item2');

      Error? commandError;
      final List<String> output = await runCapturingPrint(runner, <String>[
        'dart-test',
        '--package-tags=${configFile.path}',
      ], errorHandler: (Error e) => commandError = e);

      expect(commandError, isA<ToolExit>());
      expect(output, containsAllInOrder(<Matcher>[contains('is not a valid YAML map.')]));
    });

    test('dart-define forwards repeated defines (including commas) to flutter test', () async {
      final RepositoryPackage package = createFakePackage(
        'a',
        packagesDir,
        isFlutter: true,
        extraFiles: <String>['test/empty_test.dart'],
      );

      await runCapturingPrint(runner, <String>[
        'dart-test',
        '--dart-define=foo=bar',
        '--dart-define=list=one,two',
      ]);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
            '--dart-define=foo=bar',
            '--dart-define=list=one,two',
          ], package.path),
        ]),
      );
    });

    test('dart-define fails for non-Flutter packages', () async {
      createFakePackage('a', packagesDir, extraFiles: <String>['test/empty_test.dart']);

      Error? commandError;
      final List<String> output = await runCapturingPrint(runner, <String>[
        'dart-test',
        '--dart-define=foo=bar',
      ], errorHandler: (Error e) => commandError = e);

      expect(commandError, isA<ToolExit>());
      expect(
        output,
        containsAllInOrder(<Matcher>[
          contains('--dart-define is not supported for non-Flutter packages.'),
        ]),
      );
      expect(processRunner.recordedCalls, isEmpty);
    });

    test('package-test-paths runs only exact matching packages and skips others', () async {
      final RepositoryPackage packageA = createFakePackage(
        'a',
        packagesDir,
        isFlutter: true,
        extraFiles: <String>[
          'test/l10n/a_test.dart',
          'test/special_test.dart',
          'test/other_test.dart',
          'example/test/empty_test.dart',
        ],
      );
      // Non-Flutter package is skipped when unconfigured even with --dart-define.
      createFakePackage('b', packagesDir, extraFiles: <String>['test/empty_test.dart']);

      final File pathsFile = packagesDir.fileSystem.file('paths.yaml');
      pathsFile.writeAsStringSync('''
a:
  - test/l10n/
  - test/special_test.dart
''');
      final File tagsFile = packagesDir.fileSystem.file('tags.yaml');
      tagsFile.writeAsStringSync('''
a: reduced-web-test-set
''');

      final List<String> output = await runCapturingPrint(runner, <String>[
        'dart-test',
        '--package-test-paths=${pathsFile.path}',
        '--package-tags=${tagsFile.path}',
        '--dart-define=intl4x.brittle_i18n_testing=true',
      ]);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
            '--tags=reduced-web-test-set',
            '--dart-define=intl4x.brittle_i18n_testing=true',
            'test/l10n',
            'test/special_test.dart',
          ], packageA.path),
        ]),
      );
      expect(
        output,
        containsAllInOrder(<Matcher>[
          contains('a - ran'),
          contains('a/example - skipped'),
          contains('b - skipped'),
        ]),
      );
    });

    test('package-test-paths skips all packages when config file is empty', () async {
      createFakePackage(
        'a',
        packagesDir,
        isFlutter: true,
        extraFiles: <String>['test/empty_test.dart'],
      );
      final File pathsFile = packagesDir.fileSystem.file('paths.yaml');
      pathsFile.writeAsStringSync('# comment only\n');

      await runCapturingPrint(runner, <String>[
        'dart-test',
        '--package-test-paths=${pathsFile.path}',
      ]);

      expect(processRunner.recordedCalls, isEmpty);
    });

    test('package-test-paths fails when a configured path does not exist', () async {
      createFakePackage(
        'a',
        packagesDir,
        isFlutter: true,
        extraFiles: <String>['test/empty_test.dart'],
      );
      final File pathsFile = packagesDir.fileSystem.file('paths.yaml');
      pathsFile.writeAsStringSync('''
a:
  - test/missing_test.dart
''');

      Error? commandError;
      final List<String> output = await runCapturingPrint(runner, <String>[
        'dart-test',
        '--package-test-paths=${pathsFile.path}',
      ], errorHandler: (Error e) => commandError = e);

      expect(commandError, isA<ToolExit>());
      expect(
        output,
        containsAllInOrder(<Matcher>[
          contains('Configured test path "test/missing_test.dart" does not exist in a.'),
        ]),
      );
      expect(processRunner.recordedCalls, isEmpty);
    });

    test('exclude-package-test-paths excludes matching files and directories exactly', () async {
      final RepositoryPackage packageA = createFakePackage(
        'a',
        packagesDir,
        isFlutter: true,
        extraFiles: <String>[
          'test/a_test.dart',
          'test/helper.dart',
          'test/l10n/foo_test.dart',
          'test/l10n/nested/bar_test.dart',
          'test/l10n_extra/keep_test.dart',
          'test/skip_me_test.dart',
          'test/z_test.dart',
          'example/test/l10n/keep_example_test.dart',
        ],
      );
      final RepositoryPackage packageB = createFakePackage(
        'b',
        packagesDir,
        isFlutter: true,
        extraFiles: <String>['test/b_test.dart'],
      );

      final File pathsFile = packagesDir.fileSystem.file('paths.yaml');
      pathsFile.writeAsStringSync('''
a:
  - test/l10n
  - test/skip_me_test.dart
''');

      await runCapturingPrint(runner, <String>[
        'dart-test',
        '--exclude-package-test-paths=${pathsFile.path}',
      ]);

      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
            'test/a_test.dart',
            'test/l10n_extra/keep_test.dart',
            'test/z_test.dart',
          ], packageA.path),
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
          ], getExampleDir(packageA).path),
          ProcessCall(getFlutterCommand(mockPlatform), const <String>[
            'test',
            '--color',
          ], packageB.path),
        ]),
      );
    });

    test('exclude-package-test-paths skips package when all tests are excluded', () async {
      createFakePackage(
        'a',
        packagesDir,
        isFlutter: true,
        extraFiles: <String>['test/l10n/only_test.dart'],
      );
      final File pathsFile = packagesDir.fileSystem.file('paths.yaml');
      pathsFile.writeAsStringSync('''
a:
  - test/l10n
''');

      final List<String> output = await runCapturingPrint(runner, <String>[
        'dart-test',
        '--exclude-package-test-paths=${pathsFile.path}',
      ]);

      expect(processRunner.recordedCalls, isEmpty);
      expect(
        output,
        containsAllInOrder(<Matcher>[
          contains('SKIPPING: All tests were excluded by --exclude-package-test-paths.'),
        ]),
      );
    });

    test('exclude-package-test-paths fails when a configured path does not exist', () async {
      createFakePackage(
        'a',
        packagesDir,
        isFlutter: true,
        extraFiles: <String>['test/a_test.dart'],
      );
      final File pathsFile = packagesDir.fileSystem.file('paths.yaml');
      pathsFile.writeAsStringSync('''
a:
  - test/l10n
''');

      Error? commandError;
      final List<String> output = await runCapturingPrint(runner, <String>[
        'dart-test',
        '--exclude-package-test-paths=${pathsFile.path}',
      ], errorHandler: (Error e) => commandError = e);

      expect(commandError, isA<ToolExit>());
      expect(
        output,
        containsAllInOrder(<Matcher>[
          contains('Configured test path "test/l10n" does not exist in a.'),
        ]),
      );
    });

    test('package-test-paths and exclude-package-test-paths are mutually exclusive', () async {
      final File pathsFile = packagesDir.fileSystem.file('paths.yaml');
      pathsFile.writeAsStringSync('a:\n  - test/l10n\n');

      Error? commandError;
      final List<String> output = await runCapturingPrint(runner, <String>[
        'dart-test',
        '--package-test-paths=${pathsFile.path}',
        '--exclude-package-test-paths=${pathsFile.path}',
      ], errorHandler: (Error e) => commandError = e);

      expect(commandError, isA<ToolExit>());
      expect(
        output,
        containsAllInOrder(<Matcher>[
          contains(
            'Only one of --package-test-paths and --exclude-package-test-paths may be specified.',
          ),
        ]),
      );
    });

    test('package-test-paths rejects invalid config files and paths', () async {
      final cases = <String, String>{
        'missing file': '',
        'not a map': '- test/a_test.dart',
        'not a list': 'a: test/a_test.dart',
        'non-string element': 'a:\n  - 123',
        'absolute path': 'a:\n  - /test/a_test.dart',
        'backslash path': 'a:\n  - test\\\\a_test.dart',
        'outside test dir': 'a:\n  - lib/a.dart',
        'parent traversal': 'a:\n  - test/../lib/a.dart',
      };

      for (final MapEntry<String, String> entry in cases.entries) {
        final String filePath;
        if (entry.key == 'missing file') {
          filePath = 'does_not_exist.yaml';
        } else {
          final File file = packagesDir.fileSystem.file(
            'bad_${entry.key.replaceAll(' ', '_')}.yaml',
          );
          file.writeAsStringSync(entry.value);
          filePath = file.path;
        }
        Error? commandError;
        await runCapturingPrint(runner, <String>[
          'dart-test',
          '--package-test-paths=$filePath',
        ], errorHandler: (Error e) => commandError = e);
        expect(commandError, isA<ToolExit>(), reason: entry.key);
      }
    });

    group('file filtering', () {
      test('runs command for changes to Dart source', () async {
        createFakePackage('package_a', packagesDir);

        gitProcessRunner.mockProcessesForExecutable['git-diff'] = <FakeProcessInfo>[
          FakeProcessInfo(
            MockProcess(
              stdout: '''
packages/package_a/foo.dart
''',
            ),
          ),
        ];

        final List<String> output = await runCapturingPrint(runner, <String>['test']);

        expect(output, containsAllInOrder(<Matcher>[contains('Running for package_a')]));
      });

      const files = <String>[
        'foo.java',
        'foo.kt',
        'foo.m',
        'foo.swift',
        'foo.c',
        'foo.cc',
        'foo.cpp',
        'foo.h',
      ];
      for (final file in files) {
        test('skips command for changes to non-Dart source $file', () async {
          createFakePackage('package_a', packagesDir);

          gitProcessRunner.mockProcessesForExecutable['git-diff'] = <FakeProcessInfo>[
            FakeProcessInfo(
              MockProcess(
                stdout:
                    '''
packages/package_a/$file
''',
              ),
            ),
          ];

          final List<String> output = await runCapturingPrint(runner, <String>['test']);

          expect(output, isNot(containsAllInOrder(<Matcher>[contains('Running for package_a')])));
          expect(output, containsAllInOrder(<Matcher>[contains('SKIPPING ALL PACKAGES')]));
        });
      }

      test('skips commands if all files should be ignored', () async {
        createFakePackage('package_a', packagesDir);

        gitProcessRunner.mockProcessesForExecutable['git-diff'] = <FakeProcessInfo>[
          FakeProcessInfo(
            MockProcess(
              stdout: '''
README.md
SUGGESTED_REVIEWERS.md
packages/package_a/CHANGELOG.md
''',
            ),
          ),
        ];

        final List<String> output = await runCapturingPrint(runner, <String>['test']);

        expect(output, isNot(containsAllInOrder(<Matcher>[contains('Running for package_a')])));
        expect(output, containsAllInOrder(<Matcher>[contains('SKIPPING ALL PACKAGES')]));
      });
    });
  });
}
