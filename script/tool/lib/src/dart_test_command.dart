// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:file/file.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

import 'common/core.dart';
import 'common/file_filters.dart';
import 'common/file_utils.dart';
import 'common/output_utils.dart';
import 'common/package_looping_command.dart';
import 'common/plugin_utils.dart';
import 'common/pub_utils.dart';
import 'common/repository_package.dart';

const int _exitUnknownTestPlatform = 3;
const int _exitNoTestsRan = 79;

enum _TestPlatform {
  // Must run in the command-line VM.
  vm,
  // Must run in a browser.
  browser,
}

/// A command to run Dart unit tests for packages.
class DartTestCommand extends PackageLoopingCommand {
  /// Creates an instance of the test command.
  DartTestCommand(super.packagesDir, {super.processRunner, super.platform, super.gitDir}) {
    argParser.addOption(
      kEnableExperiment,
      defaultsTo: '',
      help:
          'Runs Dart unit tests in Dart VM with the given experiments enabled. '
          'See https://github.com/dart-lang/sdk/blob/main/docs/process/experimental-flags.md '
          'for details.',
    );
    argParser.addOption(
      _platformFlag,
      help:
          'Runs tests on the given platform instead of the default platform '
          '("vm" in most cases, "chrome" for web plugin implementations).',
    );
    argParser.addFlag(kWebWasmFlag, help: 'Compile to WebAssembly rather than JavaScript');
    argParser.addOption(
      _packageTagsFlag,
      help:
          'Path to a YAML file that maps packages to tags to run for that '
          'package. Packages are identified by their path relative to the '
          'packages directory (e.g., "foo" or "foo/foo_android").',
    );
    argParser.addMultiOption(
      _dartDefineFlag,
      splitCommas: false,
      help:
          'Additional key=value environment declarations passed to '
          '"flutter test". Not supported for non-Flutter packages.',
    );
    argParser.addOption(
      _packageTestPathsFlag,
      help:
          'Path to a YAML file mapping exact package paths relative to the '
          'packages directory (e.g., "foo" or "foo/example"; entries do not '
          'apply to nested subpackages) to lists of relative POSIX test paths '
          'inside "test/" to run. Packages without entries are skipped.',
    );
    argParser.addOption(
      _excludePackageTestPathsFlag,
      help:
          'Path to a YAML file mapping exact package paths relative to the '
          'packages directory (e.g., "foo" or "foo/example"; entries do not '
          'apply to nested subpackages) to lists of relative POSIX test paths '
          'inside "test/" to exclude from the default "*_test.dart" discovery.',
    );
  }

  static const String _platformFlag = 'platform';
  static const String _packageTagsFlag = 'package-tags';
  static const String _dartDefineFlag = 'dart-define';
  static const String _packageTestPathsFlag = 'package-test-paths';
  static const String _excludePackageTestPathsFlag = 'exclude-package-test-paths';

  Map<String, String>? _packageTags;
  Map<String, List<String>>? _packageTestPaths;
  Map<String, List<String>>? _excludePackageTestPaths;

  @override
  final String name = 'dart-test';

  // TODO(stuartmorgan): Eventually remove 'test', which is a legacy name from
  // before there were other test commands that made it ambiguous. For now it's
  // an alias to avoid breaking people's workflows.
  @override
  List<String> get aliases => <String>['test', 'test-dart'];

  @override
  final String description =
      'Runs the Dart tests for all packages.\n\n'
      'This command requires "flutter" to be in your path.';

  @override
  PackageLoopingType get packageLoopingType => PackageLoopingType.includeAllSubpackages;

  @override
  bool shouldIgnoreRepoLevelFile(String path) => isRepoLevelNonCodeImpactingFile(path);

  @override
  bool shouldIgnorePackageLevelFile(String path) {
    return isNativeCodeFile(path) || isPackageSupportFile(path);
  }

  @override
  Future<void> initializeRun() async {
    _initializePackageTags();
    _initializePackageTestPaths();
  }

  @override
  Future<PackageResult> runForPackage(RepositoryPackage package) async {
    if (!package.testDirectory.existsSync()) {
      return PackageResult.skip('No test/ directory.');
    }

    String? platform = getNullableStringArg(_platformFlag);

    // Skip running plugin tests for non-web-supporting plugins (or non-web
    // federated plugin implementations) on web, since there's no reason to
    // expect them to work.
    final bool webPlatform = platform != null && platform != 'vm';
    final explicitVMPlatform = platform == 'vm';
    final bool isWebOnlyPluginImplementation =
        pluginSupportsPlatform(platformWeb, package, requiredMode: PlatformSupport.inline) &&
        package.directory.basename.endsWith('_web');
    if (webPlatform) {
      if (isFlutterPlugin(package) && !pluginSupportsPlatform(platformWeb, package)) {
        return PackageResult.skip("Non-web plugin tests don't need web testing.");
      }
      if (_testOnTarget(package) == _TestPlatform.vm) {
        // This explict skip is necessary because trying to run tests in a mode
        // that the package has opted out of returns a non-zero exit code.
        return PackageResult.skip('Package has opted out of non-vm testing.');
      }
    } else if (explicitVMPlatform) {
      if (isWebOnlyPluginImplementation) {
        return PackageResult.skip("Web plugin tests don't need vm testing.");
      }
      final _TestPlatform? target = _testOnTarget(package);
      if (target != null && _testOnTarget(package) != _TestPlatform.vm) {
        // This explict skip is necessary because trying to run tests in a mode
        // that the package has opted out of returns a non-zero exit code.
        return PackageResult.skip('Package has opted out of vm testing.');
      }
    } else if (platform == null && isWebOnlyPluginImplementation) {
      // If no explicit mode is requested, run web plugin implementations in
      // Chrome since their tests are not expected to work in vm mode. This
      // allows easily running all unit tests locally, without having to run
      // both modes.
      platform = 'chrome';
    }

    final List<String>? testPaths;
    final String? packageKey = _packageKey(package);
    if (_packageTestPaths != null) {
      final List<String>? configured = packageKey == null ? null : _packageTestPaths![packageKey];
      if (configured == null || configured.isEmpty) {
        return PackageResult.skip('No test paths configured.');
      }
      final String? missingPath = _findMissingTestPath(package, configured);
      if (missingPath != null) {
        printError('Configured test path "$missingPath" does not exist in $packageKey.');
        return PackageResult.fail(<String>['Configured test path "$missingPath" does not exist.']);
      }
      testPaths = configured;
    } else if (_excludePackageTestPaths != null) {
      final List<String>? excluded = packageKey == null
          ? null
          : _excludePackageTestPaths![packageKey];
      if (excluded != null && excluded.isNotEmpty) {
        final String? missingPath = _findMissingTestPath(package, excluded);
        if (missingPath != null) {
          printError('Configured test path "$missingPath" does not exist in $packageKey.');
          return PackageResult.fail(<String>[
            'Configured test path "$missingPath" does not exist.',
          ]);
        }
        final List<String> remaining = _findRemainingTestFiles(package, excluded: excluded);
        if (remaining.isEmpty) {
          return PackageResult.skip('All tests were excluded by --$_excludePackageTestPathsFlag.');
        }
        testPaths = remaining;
      } else {
        testPaths = null;
      }
    } else {
      testPaths = null;
    }

    // Whether to run web tests compiled to wasm.
    final bool wasm = platform != 'vm' && getBoolArg(kWebWasmFlag);

    final String? tag = _getTagForPackage(package);
    final List<String> dartDefines = getStringListArg(_dartDefineFlag);
    final int exitCode;
    if (package.requiresFlutter()) {
      exitCode = await _runFlutterTests(
        package,
        platform: platform,
        wasm: wasm,
        tag: tag,
        dartDefines: dartDefines,
        testPaths: testPaths,
      );
    } else {
      if (dartDefines.isNotEmpty) {
        printError('--$_dartDefineFlag is not supported for non-Flutter packages.');
        return PackageResult.fail(<String>[
          '--$_dartDefineFlag is not supported for non-Flutter packages.',
        ]);
      }
      exitCode = await _runDartTests(
        package,
        platform: platform,
        wasm: wasm,
        tag: tag,
        testPaths: testPaths,
      );
    }
    if (tag != null && exitCode == _exitNoTestsRan) {
      return PackageResult.skip('No tests match the requested tag selector.');
    }
    return exitCode == 0 ? PackageResult.success() : PackageResult.fail();
  }

  /// Runs the Dart tests for a Flutter package, returning the process exit code.
  Future<int> _runFlutterTests(
    RepositoryPackage package, {
    String? platform,
    bool wasm = false,
    String? tag,
    List<String> dartDefines = const <String>[],
    List<String>? testPaths,
  }) async {
    final String experiment = getStringArg(kEnableExperiment);

    return processRunner.runAndStream(flutterCommand, <String>[
      'test',
      '--color',
      if (experiment.isNotEmpty) '--enable-experiment=$experiment',
      // Flutter defaults to VM mode (under a different name) and explicitly
      // setting it is deprecated, so pass nothing in that case.
      if (platform != null && platform != 'vm') '--platform=$platform',
      if (wasm) '--wasm',
      if (tag != null) '--tags=$tag',
      for (final String define in dartDefines) '--dart-define=$define',
      ...?testPaths,
    ], workingDir: package.directory);
  }

  /// Runs the Dart tests for a non-Flutter package, returning the process exit code.
  Future<int> _runDartTests(
    RepositoryPackage package, {
    String? platform,
    bool wasm = false,
    String? tag,
    List<String>? testPaths,
  }) async {
    // Unlike `flutter test`, `dart run test` does not automatically get
    // packages
    if (!await runPubGet(package, processRunner, super.platform)) {
      printError('Unable to fetch dependencies.');
      return 1;
    }

    final String experiment = getStringArg(kEnableExperiment);

    return processRunner.runAndStream('dart', <String>[
      'run',
      if (experiment.isNotEmpty) '--enable-experiment=$experiment',
      'test',
      if (platform != null) '--platform=$platform',
      if (wasm) '--compiler=dart2wasm',
      if (tag != null) '--tags=$tag',
      ...?testPaths,
    ], workingDir: package.directory);
  }

  /// Parses the `--package-tags` argument and populates the `_packageTags`
  /// map with the resulting package names to tags.
  void _initializePackageTags() {
    final packageTags = <String, String>{};
    final String? arg = getNullableStringArg(_packageTagsFlag);

    if (arg == null || arg.isEmpty) {
      _packageTags = packageTags;
      return;
    }

    final File file = packagesDir.fileSystem.file(arg);
    if (!file.existsSync()) {
      printError('The package tags file "$arg" does not exist.');
      throw ToolExit(exitInvalidArguments);
    }

    final Object? yaml = loadYaml(file.readAsStringSync());
    // Treat an empty or comment-only file as an empty map (no package tags).
    if (yaml == null) {
      _packageTags = packageTags;
      return;
    }
    if (yaml is YamlMap) {
      for (final MapEntry<dynamic, dynamic> entry in yaml.entries) {
        final pkg = entry.key.toString();
        final dynamic val = entry.value;
        if (val != null) {
          packageTags[pkg] = val.toString();
        }
      }
    } else {
      printError('The package tags file "$arg" is not a valid YAML map.');
      throw ToolExit(exitInvalidArguments);
    }
    _packageTags = packageTags;
    return;
  }

  /// Parses `--package-test-paths` or `--exclude-package-test-paths`.
  void _initializePackageTestPaths() {
    final String? includeArg = getNullableStringArg(_packageTestPathsFlag);
    final String? excludeArg = getNullableStringArg(_excludePackageTestPathsFlag);
    final bool hasInclude = includeArg != null && includeArg.isNotEmpty;
    final bool hasExclude = excludeArg != null && excludeArg.isNotEmpty;

    if (hasInclude && hasExclude) {
      printError(
        'Only one of --$_packageTestPathsFlag and '
        '--$_excludePackageTestPathsFlag may be specified.',
      );
      throw ToolExit(exitInvalidArguments);
    }

    _packageTestPaths = hasInclude ? _parsePackageTestPathsFile(includeArg) : null;
    _excludePackageTestPaths = hasExclude ? _parsePackageTestPathsFile(excludeArg) : null;
  }

  Map<String, List<String>> _parsePackageTestPathsFile(String arg) {
    final File file = packagesDir.fileSystem.file(arg);
    if (!file.existsSync()) {
      printError('The package test paths file "$arg" does not exist.');
      throw ToolExit(exitInvalidArguments);
    }

    final Object? yaml = loadYaml(file.readAsStringSync());
    final packageTestPaths = <String, List<String>>{};
    if (yaml == null) {
      return packageTestPaths;
    }
    if (yaml is! YamlMap) {
      printError('The package test paths file "$arg" is not a valid YAML map.');
      throw ToolExit(exitInvalidArguments);
    }

    for (final MapEntry<dynamic, dynamic> entry in yaml.entries) {
      final pkg = entry.key.toString();
      final dynamic value = entry.value;
      if (value == null) {
        continue;
      }
      if (value is! YamlList) {
        printError(
          'Invalid test paths entry for "$pkg" in "$arg": expected a list of path strings.',
        );
        throw ToolExit(exitInvalidArguments);
      }
      final paths = <String>[];
      for (final Object? item in value) {
        if (item is! String || item.isEmpty) {
          printError(
            'Invalid test paths entry for "$pkg" in "$arg": expected non-empty path strings.',
          );
          throw ToolExit(exitInvalidArguments);
        }
        final String normalized = p.posix.normalize(item);
        if (p.posix.isAbsolute(item) ||
            item.contains(r'\') ||
            (normalized != 'test' && !normalized.startsWith('test/'))) {
          printError(
            'Invalid test path "$item" for "$pkg" in "$arg": '
            'paths must be relative POSIX paths inside "test/".',
          );
          throw ToolExit(exitInvalidArguments);
        }
        if (!paths.contains(normalized)) {
          paths.add(normalized);
        }
      }
      packageTestPaths[pkg] = paths;
    }
    return packageTestPaths;
  }

  String? _findMissingTestPath(RepositoryPackage package, List<String> relativePaths) {
    for (final relativePath in relativePaths) {
      final String resolved = path.joinAll(<String>[
        package.directory.absolute.path,
        ...p.posix.split(relativePath),
      ]);
      if (package.directory.fileSystem.typeSync(resolved, followLinks: false) ==
          FileSystemEntityType.notFound) {
        return relativePath;
      }
    }
    return null;
  }

  List<String> _findRemainingTestFiles(
    RepositoryPackage package, {
    required List<String> excluded,
  }) {
    final remaining = <String>[];
    for (final FileSystemEntity entity in package.testDirectory.listSync(
      recursive: true,
      followLinks: false,
    )) {
      if (entity is! File || !entity.basename.endsWith('_test.dart')) {
        continue;
      }
      final String relative = relativePosixPath(
        entity,
        from: package.directory,
        platformContext: path,
      );
      if (!excluded.any(
        (String excludedPath) =>
            relative == excludedPath || p.posix.isWithin(excludedPath, relative),
      )) {
        remaining.add(relative);
      }
    }
    remaining.sort();
    return remaining;
  }

  /// Returns the tag to apply for [package] based on `--package-tags`, or null
  /// if none.
  ///
  /// This checks the package's [_packageKey], and falls back
  /// to checking the [_packageKey] of any enclosing packages
  /// up the directory tree. This allows tagging an entire plugin (including its
  /// nested examples) by simply tagging the enclosing package.
  String? _getTagForPackage(RepositoryPackage package) {
    final Map<String, String>? packageTags = _packageTags;
    if (packageTags != null && packageTags.isNotEmpty) {
      final candidates = <String>{};
      RepositoryPackage? current = package;
      while (current != null) {
        final String? key = _packageKey(current);
        if (key != null) {
          candidates.add(key);
        }
        current = current.getEnclosingPackage();
      }

      for (final candidate in candidates) {
        if (packageTags.containsKey(candidate)) {
          return packageTags[candidate];
        }
      }
    }

    return null;
  }

  /// Returns the key used by package-keyed YAML configs (such as
  /// `--package-tags` and `--package-test-paths`) to identify [package],
  /// or null if [package] is not in a packages directory.
  ///
  /// The key is the package's path relative to the packages directory that
  /// contains it, using POSIX separators (e.g., `foo`, `foo/example`, or
  /// `foo/foo_android`).
  String? _packageKey(RepositoryPackage package) {
    for (final root in <Directory>[packagesDir, thirdPartyPackagesDir]) {
      if (path.isWithin(root.absolute.path, package.directory.absolute.path)) {
        return relativePosixPath(package.directory, from: root, platformContext: path);
      }
    }
    return null;
  }

  /// Returns the required test environment, or null if none is specified.
  ///
  /// Throws if the target is not recognized.
  _TestPlatform? _testOnTarget(RepositoryPackage package) {
    final File testConfig = package.directory.childFile('dart_test.yaml');
    if (!testConfig.existsSync()) {
      return null;
    }
    final Object? root = loadYaml(testConfig.readAsStringSync());
    if (root is! YamlMap) {
      return null;
    }
    final Object? targetFilter = root['test_on'];
    if (targetFilter == null || targetFilter is! String) {
      return null;
    }
    // test_on lines can be very complex, but in pratice the packages in
    // this repo currently only need the ability to require vm or not, so a
    // simple one-target directive is all that's supported currently.
    // Making it deliberately strict avoids the possibility of accidentally
    // skipping vm coverage due to a complex expression that's not handled
    // correctly.
    switch (targetFilter) {
      case 'vm':
        return _TestPlatform.vm;
      case 'browser':
        return _TestPlatform.browser;
      default:
        printError(
          'Unknown "test_on" value: "$targetFilter"\n'
          "If this value needs to be supported for this package's tests, "
          'please update the repository tooling to support more test_on '
          'modes.',
        );
        throw ToolExit(_exitUnknownTestPlatform);
    }
  }
}
