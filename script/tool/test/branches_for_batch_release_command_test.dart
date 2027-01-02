// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:args/command_runner.dart';
import 'package:file/file.dart';
import 'package:flutter_plugin_tools/src/branches_for_batch_release_command.dart';
import 'package:flutter_plugin_tools/src/common/core.dart';
import 'package:git/git.dart';
import 'package:platform/platform.dart';
import 'package:test/test.dart';

import 'mocks.dart';

import 'util.dart';

void main() {
  late NativePlatform mockPlatform;
  late Directory packagesDir;
  late RecordingProcessRunner processRunner;
  late RecordingProcessRunner gitProcessRunner;
  late CommandRunner<void> runner;

  void createPendingChangelogFile(RepositoryPackage package, String name, String content) {
    final File pendingChangelog =
        package.directory.childDirectory('pending_changelogs').childFile(name)
          ..createSync(recursive: true);
    pendingChangelog.writeAsStringSync(content);
  }

  Future<List<String>> runBatchCommand({void Function(Error error)? errorHandler}) =>
      runCapturingPrint(runner, <String>[
        'branches-for-batch-release',
        '--packages=a_package',
        '--branch=release-branch',
        '--remote=origin',
      ], errorHandler: errorHandler);

  RepositoryPackage createTestPackage({String version = '1.0.0'}) {
    final RepositoryPackage package = createFakePackage('a_package', packagesDir, version: version);

    package.changelogFile.writeAsStringSync('''
## $version

- Old changes
''');
    package.directory.childDirectory('pending_changelogs').createSync();
    return package;
  }

  List<ProcessCall> getExpectedGitCalls(
    String version, {
    bool includesB = false,
    bool includesC = false,
  }) {
    final rmFiles = <String>['/packages/a_package/pending_changelogs/a.yaml'];
    if (includesB) {
      rmFiles.add('/packages/a_package/pending_changelogs/b.yaml');
    }
    if (includesC) {
      rmFiles.add('/packages/a_package/pending_changelogs/c.yaml');
    }

    return <ProcessCall>[
      ProcessCall('git-branch', <String>['release-a_package-$version'], null),
      const ProcessCall('git-checkout', <String>['-b', 'release-branch'], null),
      ProcessCall('git-rm', rmFiles, null),
      const ProcessCall('git-add', <String>[
        '/packages/a_package/pubspec.yaml',
        '/packages/a_package/CHANGELOG.md',
      ], null),
      const ProcessCall('git-commit', <String>[
        '-m',
        '[a_package] Prepare for batch release',
      ], null),
      ProcessCall('git-push', <String>['origin', 'release-a_package-$version'], null),
      const ProcessCall('git-push', <String>['origin', 'release-branch'], null),
    ];
  }

  /// Expects that no branches were pushed to the remote.
  void expectNoPush() {
    expect(
      gitProcessRunner.recordedCalls.map((ProcessCall call) => call.executable),
      isNot(contains('git-push')),
    );
  }

  setUp(() {
    mockPlatform = createMockPlatform();
    final GitDir gitDir;
    (:packagesDir, :processRunner, :gitProcessRunner, :gitDir) = configureBaseCommandMocks(
      platform: mockPlatform,
    );
    final command = BranchesForBatchReleaseCommand(
      packagesDir,
      processRunner: processRunner,
      gitDir: gitDir,
      platform: mockPlatform,
    );
    runner = CommandRunner<void>(
      'branches_for_batch_release_command',
      'Test for branches_for_batch_release_command',
    );
    runner.addCommand(command);
  });

  group('happy path', () {
    test('can bump minor', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A new feature
version: minor
''');

      final List<String> output = await runBatchCommand();

      expect(
        output,
        containsAllInOrder(<String>[
          'Parsing package "a_package"...',
          '  Creating new branch "release-branch"...',
          '  Pushing branch release-branch to remote origin...',
        ]),
      );

      expect(package.pubspecFile.readAsStringSync(), contains('version: 1.1.0'));
      final String changelogContent = package.changelogFile.readAsStringSync();
      expect(changelogContent, startsWith('## 1.1.0'));
      expect(changelogContent, contains('A new feature'));
      expect(gitProcessRunner.recordedCalls, orderedEquals(getExpectedGitCalls('1.1.0')));
    });

    test('can bump major', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A new feature
version: major
''');

      final List<String> output = await runBatchCommand();

      expect(
        output,
        containsAllInOrder(<String>[
          'Parsing package "a_package"...',
          '  Creating new branch "release-branch"...',
          '  Pushing branch release-branch to remote origin...',
        ]),
      );

      expect(package.pubspecFile.readAsStringSync(), contains('version: 2.0.0'));
      final String changelogContent = package.changelogFile.readAsStringSync();
      expect(changelogContent, startsWith('## 2.0.0'));
      expect(changelogContent, contains('A new feature'));
      expect(gitProcessRunner.recordedCalls, orderedEquals(getExpectedGitCalls('2.0.0')));
    });

    test('can bump patch', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A new feature
version: patch
''');

      final List<String> output = await runBatchCommand();

      expect(
        output,
        containsAllInOrder(<String>[
          'Parsing package "a_package"...',
          '  Creating new branch "release-branch"...',
          '  Pushing branch release-branch to remote origin...',
        ]),
      );

      expect(package.pubspecFile.readAsStringSync(), contains('version: 1.0.1'));
      final String changelogContent = package.changelogFile.readAsStringSync();
      expect(changelogContent, startsWith('## 1.0.1'));
      expect(changelogContent, contains('A new feature'));
      expect(gitProcessRunner.recordedCalls, orderedEquals(getExpectedGitCalls('1.0.1')));
    });

    test('bumps major version when promoting to 1.0', () async {
      final RepositoryPackage package = createTestPackage(version: '0.1.0');
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: The big release
version: promote
''');

      final List<String> output = await runBatchCommand();

      expect(
        output,
        containsAllInOrder(<String>[
          'Parsing package "a_package"...',
          '  Creating new branch "release-branch"...',
          '  Pushing branch release-branch to remote origin...',
        ]),
      );

      expect(package.pubspecFile.readAsStringSync(), contains('version: 1.0.0'));
      final String changelogContent = package.changelogFile.readAsStringSync();
      expect(changelogContent, startsWith('## 1.0.0'));
      expect(changelogContent, contains('The big release'));
      expect(gitProcessRunner.recordedCalls, orderedEquals(getExpectedGitCalls('1.0.0')));
    });

    test('bumps "patch" version for minor pre-1.0', () async {
      final RepositoryPackage package = createTestPackage(version: '0.1.0');
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A new feature
version: minor
''');

      final List<String> output = await runBatchCommand();

      expect(
        output,
        containsAllInOrder(<String>[
          'Parsing package "a_package"...',
          '  Creating new branch "release-branch"...',
          '  Pushing branch release-branch to remote origin...',
        ]),
      );

      expect(package.pubspecFile.readAsStringSync(), contains('version: 0.1.1'));
      final String changelogContent = package.changelogFile.readAsStringSync();
      expect(changelogContent, startsWith('## 0.1.1'));
      expect(changelogContent, contains('A new feature'));
      expect(gitProcessRunner.recordedCalls, orderedEquals(getExpectedGitCalls('0.1.1')));
    });

    test('bumps "minor" version for major in pre-1.0', () async {
      final RepositoryPackage package = createTestPackage(version: '0.1.0');
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A new feature
version: major
''');

      final List<String> output = await runBatchCommand();

      expect(
        output,
        containsAllInOrder(<String>[
          'Parsing package "a_package"...',
          '  Creating new branch "release-branch"...',
          '  Pushing branch release-branch to remote origin...',
        ]),
      );

      expect(package.pubspecFile.readAsStringSync(), contains('version: 0.2.0'));
      final String changelogContent = package.changelogFile.readAsStringSync();
      expect(changelogContent, startsWith('## 0.2.0'));
      expect(changelogContent, contains('A new feature'));
      expect(gitProcessRunner.recordedCalls, orderedEquals(getExpectedGitCalls('0.2.0')));
    });

    test('bumps build number for patch in pre-1.0', () async {
      final RepositoryPackage package = createTestPackage(version: '0.1.0');
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A new feature
version: patch
''');

      final List<String> output = await runBatchCommand();

      expect(
        output,
        containsAllInOrder(<String>[
          'Parsing package "a_package"...',
          '  Creating new branch "release-branch"...',
          '  Pushing branch release-branch to remote origin...',
        ]),
      );

      expect(package.pubspecFile.readAsStringSync(), contains('version: 0.1.0+1'));
      final String changelogContent = package.changelogFile.readAsStringSync();
      expect(changelogContent, startsWith('## 0.1.0+1'));
      expect(changelogContent, contains('A new feature'));
      expect(gitProcessRunner.recordedCalls, orderedEquals(getExpectedGitCalls('0.1.0+1')));
    });

    test('merges multiple changelogs, minor and major', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A new feature
version: minor
''');
      createPendingChangelogFile(package, 'b.yaml', '''
changelog: A breaking change
version: major
''');

      final List<String> output = await runBatchCommand();

      expect(
        output,
        containsAllInOrder(<String>[
          'Parsing package "a_package"...',
          '  Creating new branch "release-branch"...',
          '  Pushing branch release-branch to remote origin...',
        ]),
      );

      expect(package.pubspecFile.readAsStringSync(), contains('version: 2.0.0'));
      final String changelogContent = package.changelogFile.readAsStringSync();
      expect(changelogContent, startsWith('## 2.0.0'));
      expect(changelogContent, contains('A new feature'));
      expect(changelogContent, contains('A breaking change'));
      expect(
        gitProcessRunner.recordedCalls,
        orderedEquals(getExpectedGitCalls('2.0.0', includesB: true)),
      );
    });

    test('merges multiple changelogs, minor and patch', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A new feature
version: minor
''');
      createPendingChangelogFile(package, 'b.yaml', '''
changelog: A bug fix
version: patch
''');

      final List<String> output = await runBatchCommand();

      expect(
        output,
        containsAllInOrder(<String>[
          'Parsing package "a_package"...',
          '  Creating new branch "release-branch"...',
          '  Pushing branch release-branch to remote origin...',
        ]),
      );

      expect(package.pubspecFile.readAsStringSync(), contains('version: 1.1.0'));
      final String changelogContent = package.changelogFile.readAsStringSync();
      expect(changelogContent, startsWith('## 1.1.0'));
      expect(changelogContent, contains('A new feature'));
      expect(changelogContent, contains('A bug fix'));
      expect(
        gitProcessRunner.recordedCalls,
        orderedEquals(getExpectedGitCalls('1.1.0', includesB: true)),
      );
    });

    test('merges multiple changelogs, major and patch', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A breaking change
version: major
''');
      createPendingChangelogFile(package, 'b.yaml', '''
changelog: A bug fix
version: patch
''');

      final List<String> output = await runBatchCommand();

      expect(
        output,
        containsAllInOrder(<String>[
          'Parsing package "a_package"...',
          '  Creating new branch "release-branch"...',
          '  Pushing branch release-branch to remote origin...',
        ]),
      );

      expect(package.pubspecFile.readAsStringSync(), contains('version: 2.0.0'));
      final String changelogContent = package.changelogFile.readAsStringSync();
      expect(changelogContent, startsWith('## 2.0.0'));
      expect(changelogContent, contains('A breaking change'));
      expect(changelogContent, contains('A bug fix'));
      expect(
        gitProcessRunner.recordedCalls,
        orderedEquals(getExpectedGitCalls('2.0.0', includesB: true)),
      );
    });

    test('merges multiple changelogs, minor, major and patch', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A new feature
version: minor
''');
      createPendingChangelogFile(package, 'b.yaml', '''
changelog: A breaking change
version: major
''');
      createPendingChangelogFile(package, 'c.yaml', '''
changelog: A bug fix
version: patch
''');

      final List<String> output = await runBatchCommand();

      expect(
        output,
        containsAllInOrder(<String>[
          'Parsing package "a_package"...',
          '  Creating new branch "release-branch"...',
          '  Pushing branch release-branch to remote origin...',
        ]),
      );

      expect(package.pubspecFile.readAsStringSync(), contains('version: 2.0.0'));
      final String changelogContent = package.changelogFile.readAsStringSync();
      expect(changelogContent, startsWith('## 2.0.0'));
      expect(changelogContent, contains('A new feature'));
      expect(changelogContent, contains('A breaking change'));
      expect(changelogContent, contains('A bug fix'));
      expect(
        gitProcessRunner.recordedCalls,
        orderedEquals(getExpectedGitCalls('2.0.0', includesB: true, includesC: true)),
      );
    });

    test('merges multiple changelogs with same version', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A new feature
version: minor
''');
      createPendingChangelogFile(package, 'b.yaml', '''
changelog: Another new feature
version: minor
''');

      final List<String> output = await runBatchCommand();

      expect(
        output,
        containsAllInOrder(<String>[
          'Parsing package "a_package"...',
          '  Creating new branch "release-branch"...',
          '  Pushing branch release-branch to remote origin...',
        ]),
      );

      expect(package.pubspecFile.readAsStringSync(), contains('version: 1.1.0'));
      final String changelogContent = package.changelogFile.readAsStringSync();
      expect(changelogContent, startsWith('## 1.1.0'));
      expect(changelogContent, contains('A new feature'));
      expect(changelogContent, contains('Another new feature'));
      expect(
        gitProcessRunner.recordedCalls,
        orderedEquals(getExpectedGitCalls('1.1.0', includesB: true)),
      );
    });

    test('mix of skip and other version changes', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A new feature
version: minor
''');
      createPendingChangelogFile(package, 'b.yaml', '''
changelog: A documentation update
version: skip
''');

      final List<String> output = await runBatchCommand();

      expect(
        output,
        containsAllInOrder(<String>[
          'Parsing package "a_package"...',
          '  Creating new branch "release-branch"...',
          '  Pushing branch release-branch to remote origin...',
        ]),
      );

      expect(package.pubspecFile.readAsStringSync(), contains('version: 1.1.0'));
      final String changelogContent = package.changelogFile.readAsStringSync();
      expect(changelogContent, startsWith('## 1.1.0'));
      expect(changelogContent, contains('A new feature'));
      expect(changelogContent, contains('A documentation update'));
      expect(
        gitProcessRunner.recordedCalls,
        orderedEquals(getExpectedGitCalls('1.1.0', includesB: true)),
      );
    });

    test('skips version update', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A new feature
version: skip
''');

      final List<String> output = await runBatchCommand();

      expect(
        output,
        containsAllInOrder(<String>[
          'Parsing package "a_package"...',
          'No version change specified in pending changelogs for a_package.',
        ]),
      );
      expect(package.pubspecFile.readAsStringSync(), contains('version: 1.0.0'));
      expect(package.changelogFile.readAsStringSync(), startsWith('## 1.0.0'));
      expect(gitProcessRunner.recordedCalls, orderedEquals(<ProcessCall>[]));
    });

    test('handles no changelog files', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      final List<String> output = await runBatchCommand();

      expect(
        output,
        containsAllInOrder(<String>[
          'Parsing package "a_package"...',
          'No pending changelogs found for a_package.',
        ]),
      );
      expect(package.pubspecFile.readAsStringSync(), contains('version: 1.0.0'));
      expect(package.changelogFile.readAsStringSync(), startsWith('## 1.0.0'));
      expect(gitProcessRunner.recordedCalls, orderedEquals(<ProcessCall>[]));
    });

    test('replaces ## NEXT with new version', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      // Overwrite changelog to have ## NEXT
      package.changelogFile.writeAsStringSync('''
## NEXT

- Existing unreleased change
''');

      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A new feature
version: minor
''');

      final List<String> output = await runBatchCommand();

      expect(
        output,
        containsAllInOrder(<String>[
          'Parsing package "a_package"...',
          '  Creating new branch "release-branch"...',
        ]),
      );

      final String changelogContent = package.changelogFile.readAsStringSync();
      expect(changelogContent, '''
## 1.1.0

A new feature
- Existing unreleased change
''');
    });

    test('replaces version placeholder in package files', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      final File libFile = package.libDirectory.childFile('a_package.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync('''
@Deprecated(
  'Use bar instead. '
  'This feature was deprecated in v{{NEXT_VERSION}}.',
)
void foo() {}
''');
      final File libSubdirectoryFile =
          package.libDirectory.childDirectory('src').childFile('impl.dart')
            ..createSync(recursive: true)
            ..writeAsStringSync('// Since {{NEXT_VERSION}}, and again {{NEXT_VERSION}}.\n');
      final File exampleFile =
          package.directory.childDirectory('example').childDirectory('lib').childFile('main.dart')
            ..createSync(recursive: true)
            ..writeAsStringSync('// Since {{NEXT_VERSION}}.\n');
      final File nonDartLibFile = package.libDirectory.childFile('notes.txt')
        ..writeAsStringSync('{{NEXT_VERSION}}');
      final File readmeFile = package.directory.childFile('README.md')
        ..writeAsStringSync('Since {{NEXT_VERSION}}.');
      final File untouchedFile = package.libDirectory.childFile('other.dart')
        ..writeAsStringSync('void bar() {}\n');
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: Deprecates foo.
version: minor
''');

      final List<String> output = await runBatchCommand();

      expect(
        output,
        containsAllInOrder(<String>[
          '  Replaced {{NEXT_VERSION}} with 1.1.0 in:',
          '    lib/a_package.dart',
          '    lib/src/impl.dart',
        ]),
      );
      expect(libFile.readAsStringSync(), '''
@Deprecated(
  'Use bar instead. '
  'This feature was deprecated in v1.1.0.',
)
void foo() {}
''');
      expect(libSubdirectoryFile.readAsStringSync(), '// Since 1.1.0, and again 1.1.0.\n');
      expect(exampleFile.readAsStringSync(), '// Since {{NEXT_VERSION}}.\n');
      expect(nonDartLibFile.readAsStringSync(), '{{NEXT_VERSION}}');
      expect(readmeFile.readAsStringSync(), 'Since {{NEXT_VERSION}}.');
      expect(untouchedFile.readAsStringSync(), 'void bar() {}\n');
      expect(
        gitProcessRunner.recordedCalls,
        contains(
          const ProcessCall('git-add', <String>[
            '/packages/a_package/pubspec.yaml',
            '/packages/a_package/CHANGELOG.md',
            '/packages/a_package/lib/a_package.dart',
            '/packages/a_package/lib/src/impl.dart',
          ], null),
        ),
      );
      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall('dart', const <String>['pub', 'get'], package.path),
          ProcessCall('dart', const <String>[
            'format',
            '/packages/a_package/lib/a_package.dart',
            '/packages/a_package/lib/src/impl.dart',
          ], package.path),
        ]),
      );
    });

    test('does not format when there are no version placeholders', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      package.libDirectory.childFile('a_package.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync('void foo() {}\n');
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A change.
version: minor
''');

      await runBatchCommand();

      expect(processRunner.recordedCalls, isEmpty);
    });

    test('does not format hand-formatted files', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      final File handFormattedFile = package.libDirectory.childFile('hand_formatted.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync('// This file is hand-formatted.\n// Since {{NEXT_VERSION}}.\n');
      final File formattedFile = package.libDirectory.childFile('a_package.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync('// Since {{NEXT_VERSION}}.\n');
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A change.
version: minor
''');

      await runBatchCommand();

      expect(
        handFormattedFile.readAsStringSync(),
        '// This file is hand-formatted.\n// Since 1.1.0.\n',
      );
      expect(formattedFile.readAsStringSync(), '// Since 1.1.0.\n');
      expect(
        gitProcessRunner.recordedCalls,
        contains(
          const ProcessCall('git-add', <String>[
            '/packages/a_package/pubspec.yaml',
            '/packages/a_package/CHANGELOG.md',
            '/packages/a_package/lib/a_package.dart',
            '/packages/a_package/lib/hand_formatted.dart',
          ], null),
        ),
      );
      expect(
        processRunner.recordedCalls,
        orderedEquals(<ProcessCall>[
          ProcessCall('dart', const <String>['pub', 'get'], package.path),
          ProcessCall('dart', const <String>[
            'format',
            '/packages/a_package/lib/a_package.dart',
          ], package.path),
        ]),
      );
    });

    test('does not run the formatter when all modified files are hand-formatted', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      final File handFormattedFile = package.libDirectory.childFile('a_package.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync('// This file is hand-formatted.\r\n// Since {{NEXT_VERSION}}.\r\n');
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A change.
version: minor
''');

      await runBatchCommand();

      expect(
        handFormattedFile.readAsStringSync(),
        '// This file is hand-formatted.\r\n// Since 1.1.0.\r\n',
      );
      expect(
        gitProcessRunner.recordedCalls,
        contains(
          const ProcessCall('git-add', <String>[
            '/packages/a_package/pubspec.yaml',
            '/packages/a_package/CHANGELOG.md',
            '/packages/a_package/lib/a_package.dart',
          ], null),
        ),
      );
      expect(processRunner.recordedCalls, isEmpty);
    });
  });

  group('error handling', () {
    test('throws when formatting fails', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      package.libDirectory.childFile('a_package.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync('// Since {{NEXT_VERSION}}.\n');
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A change.
version: minor
''');
      processRunner.mockProcessesForExecutable['dart'] = <FakeProcessInfo>[
        FakeProcessInfo(MockProcess(), <String>['pub', 'get']),
        FakeProcessInfo(MockProcess(exitCode: 1, stderr: 'format error'), <String>['format']),
      ];

      Error? commandError;
      final List<String> output = await runBatchCommand(
        errorHandler: (Error e) {
          commandError = e;
        },
      );

      expect(commandError, isA<ToolExit>());
      expect(
        output,
        containsAllInOrder(<Matcher>[contains('Failed to format files: format error')]),
      );
      expectNoPush();
    });

    test('throws when fetching dependencies for formatting fails', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      package.libDirectory.childFile('a_package.dart')
        ..createSync(recursive: true)
        ..writeAsStringSync('// Since {{NEXT_VERSION}}.\n');
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A change.
version: minor
''');
      processRunner.mockProcessesForExecutable['dart'] = <FakeProcessInfo>[
        FakeProcessInfo(MockProcess(exitCode: 1), <String>['pub', 'get']),
      ];

      Error? commandError;
      final List<String> output = await runBatchCommand(
        errorHandler: (Error e) {
          commandError = e;
        },
      );

      expect(commandError, isA<ToolExit>());
      expect(
        output,
        containsAllInOrder(<Matcher>[contains('Unable to fetch dependencies for a_package.')]),
      );
      expectNoPush();
    });

    test('throw when git-checkout fails', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A new feature
version: major
''');
      gitProcessRunner.mockProcessesForExecutable['git-checkout'] = <FakeProcessInfo>[
        FakeProcessInfo(MockProcess(stderr: 'error', exitCode: 1)),
      ];
      final List<String> output = await runBatchCommand(
        errorHandler: (Error e) {
          expect(e, isA<ToolExit>());
          expect((e as ToolExit).exitCode, 4);
        },
      );

      expect(output.last, contains('Failed to create branch release-branch: error'));
      expectNoPush();
    });

    test('throw when git-rm fails', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A new feature
version: major
''');
      gitProcessRunner.mockProcessesForExecutable['git-rm'] = <FakeProcessInfo>[
        FakeProcessInfo(MockProcess(stderr: 'error', exitCode: 1)),
      ];
      final List<String> output = await runBatchCommand(
        errorHandler: (Error e) {
          expect(e, isA<ToolExit>());
          expect((e as ToolExit).exitCode, 4);
        },
      );

      expect(
        output.last,
        contains('Failed to rm /packages/a_package/pending_changelogs/a.yaml: error'),
      );
      expectNoPush();
    });

    test('throw when git-add fails', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A new feature
version: major
''');
      gitProcessRunner.mockProcessesForExecutable['git-add'] = <FakeProcessInfo>[
        FakeProcessInfo(MockProcess(stderr: 'error', exitCode: 1)),
      ];
      final List<String> output = await runBatchCommand(
        errorHandler: (Error e) {
          expect(e, isA<ToolExit>());
          expect((e as ToolExit).exitCode, 4);
        },
      );

      expect(output.last, contains('Failed to git add: error'));
      expectNoPush();
    });

    test('throw when git-commit fails', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A new feature
version: major
''');
      gitProcessRunner.mockProcessesForExecutable['git-commit'] = <FakeProcessInfo>[
        FakeProcessInfo(MockProcess(stderr: 'error', exitCode: 1)),
      ];
      final List<String> output = await runBatchCommand(
        errorHandler: (Error e) {
          expect(e, isA<ToolExit>());
          expect((e as ToolExit).exitCode, 4);
        },
      );

      expect(output.last, contains('Failed to commit: error'));
      expectNoPush();
    });

    test('throw when git-push fails', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: A new feature
version: major
''');
      gitProcessRunner.mockProcessesForExecutable['git-push'] = <FakeProcessInfo>[
        FakeProcessInfo(MockProcess(stderr: 'error', exitCode: 1)),
      ];
      final List<String> output = await runBatchCommand(
        errorHandler: (Error e) {
          expect(e, isA<ToolExit>());
          expect((e as ToolExit).exitCode, 4);
        },
      );

      expect(output.last, contains('Failed to push to release-a_package-2.0.0: error'));
    });

    test('throws for "promote" when version >= 1.0.0', () async {
      final RepositoryPackage package = createTestPackage();
      addTearDown(() {
        package.directory.deleteSync(recursive: true);
      });
      createPendingChangelogFile(package, 'a.yaml', '''
changelog: Try to release 1.0 again
version: promote
''');

      final List<String> output = await runBatchCommand(
        errorHandler: (Error e) {
          expect(e, isA<ToolExit>());
          expect((e as ToolExit).exitCode, 3);
        },
      );

      expect(output.last, contains('"promote" is only valid for pre-1.0 packages.'));
    });
  });
}
