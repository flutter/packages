// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:convert';
import 'dart:io' as io;
import 'dart:math' as math;

import 'package:file/file.dart';
import 'package:git/git.dart';
import 'package:pub_semver/pub_semver.dart';
import 'package:yaml_edit/yaml_edit.dart';

import 'common/core.dart';
import 'common/file_utils.dart';
import 'common/output_utils.dart';
import 'common/package_command.dart';
import 'common/pub_utils.dart';
import 'common/repository_package.dart';
import 'common/version_placeholder.dart';

const int _kExitPackageMalformed = 3;
const int _kGitFailedToPush = 4;
const int _kFormatFailed = 5;

/// A command to create remote branches with release changes for a single package.
class BranchesForBatchReleaseCommand extends PackageCommand {
  /// Creates a new `branches-for-batch-release` command.
  BranchesForBatchReleaseCommand(
    super.packagesDir, {
    super.processRunner,
    super.platform,
    super.gitDir,
  }) {
    argParser.addOption(
      'branch',
      mandatory: true,
      abbr: 'b',
      help: 'The branch name to contain the release commit',
    );
    argParser.addOption(
      'remote',
      mandatory: true,
      abbr: 'r',
      help: 'The remote to push the branch to.',
    );
  }

  @override
  final String name = 'branches-for-batch-release';

  @override
  final String description = 'Creates release branches for a single package.';

  @override
  Future<void> run() async {
    final String branchName = getStringArg('branch');
    final String remoteName = getStringArg('remote');

    final List<RepositoryPackage> packages = await getTargetPackages()
        .map((PackageEnumerationEntry e) => e.package)
        .toList();
    if (packages.length != 1) {
      printError('Exactly one package must be specified.');
      throw ToolExit(2);
    }
    final RepositoryPackage package = packages.single;

    final GitDir repository = await gitDir;

    print('Parsing package "${package.displayName}"...');
    final List<PendingChangelogEntry> pendingChangelogs;
    try {
      pendingChangelogs = package.getPendingChangelogs();
    } on FormatException catch (e) {
      printError('Failed to parse pending changelogs: ${e.message}');
      throw ToolExit(_kExitPackageMalformed);
    }

    if (pendingChangelogs.isEmpty) {
      print('No pending changelogs found for ${package.displayName}.');
      return;
    }

    final Pubspec pubspec = package.parsePubspec();
    if (pubspec.version == null) {
      printError('The package has no version specified.');
      throw ToolExit(_kExitPackageMalformed);
    }
    final _ReleaseInfo releaseInfo = _getReleaseInfo(pendingChangelogs, pubspec.version!);

    if (releaseInfo.newVersion == null) {
      print(
        'No version change specified in pending changelogs for '
        '${package.displayName}.',
      );
      return;
    }

    final releaseBranchName = 'release-${package.directory.basename}-${releaseInfo.newVersion}';

    // Do all of the local work before pushing anything, so that a failure
    // doesn't leave a pushed release branch without a corresponding PR (which
    // would block future batch releases for the package).
    await _createReleaseBranch(git: repository, releaseBranchName: releaseBranchName);
    await _createHeadBranchAndCommit(
      git: repository,
      package: package,
      branchName: branchName,
      pendingChangelogFiles: pendingChangelogs
          .map<File>((PendingChangelogEntry e) => e.file)
          .toList(),
      releaseInfo: releaseInfo,
    );

    await _pushBranch(repository, remoteName, releaseBranchName);
    writeGitHubActionsOutput('release_branch', releaseBranchName);
    await _pushBranch(repository, remoteName, branchName);
  }

  /// Returns the release info for the given package.
  ///
  /// This method read through the parsed changelog entries decide the new version
  /// by following the version change rules. See [_VersionChange] for more details.
  _ReleaseInfo _getReleaseInfo(
    List<PendingChangelogEntry> pendingChangelogEntries,
    Version oldVersion,
  ) {
    final changelogs = <String>[];
    int versionIndex = VersionChange.skip.index;
    for (final entry in pendingChangelogEntries) {
      changelogs.add(entry.changelog);
      versionIndex = math.min(versionIndex, entry.version.index);
    }
    final VersionChange effectiveVersionChange = VersionChange.values[versionIndex];
    if (effectiveVersionChange == VersionChange.promote && oldVersion.major != 0) {
      printError('"promote" is only valid for pre-1.0 packages.');
      throw ToolExit(_kExitPackageMalformed);
    }

    final Version? newVersion = _newVersionFollowingDartSemVer(oldVersion, effectiveVersionChange);
    return _ReleaseInfo(newVersion, changelogs);
  }

  Version? _newVersionFollowingDartSemVer(Version oldVersion, VersionChange change) {
    if (oldVersion.major == 0) {
      final oldBuildNumber = oldVersion.build.isEmpty ? 0 : oldVersion.build.first as int;
      return switch (change) {
        VersionChange.skip => null,
        VersionChange.promote => Version(1, 0, 0),
        VersionChange.major => Version(0, oldVersion.minor + 1, 0),
        VersionChange.minor => Version(0, oldVersion.minor, oldVersion.patch + 1),
        VersionChange.patch => Version(
          0,
          oldVersion.minor,
          oldVersion.patch,
          build: '${oldBuildNumber + 1}',
        ),
      };
    } else {
      return switch (change) {
        VersionChange.skip => null,
        VersionChange.promote => throw ArgumentError('promote is only valid for pre-1.0 packages.'),
        VersionChange.major => Version(oldVersion.major + 1, 0, 0),
        VersionChange.minor => Version(oldVersion.major, oldVersion.minor + 1, 0),
        VersionChange.patch => Version(oldVersion.major, oldVersion.minor, oldVersion.patch + 1),
      };
    }
  }

  /// Creates a local release branch at the current HEAD.
  ///
  /// Throws a [ToolExit] if creating the branch fails.
  Future<void> _createReleaseBranch({
    required GitDir git,
    required String releaseBranchName,
  }) async {
    print('  Creating release branch "$releaseBranchName"...');
    final io.ProcessResult releaseBranchResult = await git.runCommand(<String>[
      'branch',
      releaseBranchName,
    ]);
    if (releaseBranchResult.exitCode != 0) {
      printError(
        'Failed to create release branch $releaseBranchName: ${releaseBranchResult.stderr}',
      );
      throw ToolExit(_kGitFailedToPush);
    }
  }

  /// Creates a branch with a commit that contains the changes for the release.
  ///
  /// This method will create a new branch, update the pubspec.yaml, update the
  /// changelog, replace version placeholders, remove the pending changelog
  /// files, stage the changes, and commit them.
  ///
  /// Throws a [ToolExit] if any of the steps fail.
  Future<void> _createHeadBranchAndCommit({
    required GitDir git,
    required RepositoryPackage package,
    required String branchName,
    required List<File> pendingChangelogFiles,
    required _ReleaseInfo releaseInfo,
  }) async {
    print('  Creating new branch "$branchName"...');
    final io.ProcessResult checkoutResult = await git.runCommand(<String>[
      'checkout',
      '-b',
      branchName,
    ]);
    if (checkoutResult.exitCode != 0) {
      printError('Failed to create branch $branchName: ${checkoutResult.stderr}');
      throw ToolExit(_kGitFailedToPush);
    }

    _updatePubspec(package, releaseInfo.newVersion!);
    _updateChangelog(package, releaseInfo);
    final List<File> filesWithPlaceholders = await _replaceVersionPlaceholders(
      package,
      releaseInfo.newVersion!,
    );
    await _stageAndCommitChanges(
      git,
      package,
      pendingChangelogFiles,
      additionalFiles: filesWithPlaceholders,
    );
  }

  /// Replaces every occurrence of [nextVersionPlaceholder] in the Dart files in
  /// `lib/` of [package] with [newVersion], returning the list of modified
  /// files.
  ///
  /// This allows contributors to reference the not-yet-known release version
  /// (e.g., in deprecation messages) before the batch release determines it.
  ///
  /// Modified files are then formatted, except for those with
  /// [handFormattedPragma].
  Future<List<File>> _replaceVersionPlaceholders(
    RepositoryPackage package,
    Version newVersion,
  ) async {
    final modifiedFiles = <File>[];
    final filesToFormat = <File>[];
    for (final (:File file, :String content) in await findVersionPlaceholderFiles(
      package.directory,
      getFilesForPackage(package),
      scope: VersionPlaceholderScope.replaceable,
    )) {
      file.writeAsStringSync(content.replaceAll(nextVersionPlaceholder, newVersion.toString()));
      modifiedFiles.add(file);
      if (!LineSplitter.split(content).contains(handFormattedPragma)) {
        filesToFormat.add(file);
      }
    }
    if (modifiedFiles.isNotEmpty) {
      print('  Replaced $nextVersionPlaceholder with $newVersion in:');
      for (final file in modifiedFiles) {
        print('    ${relativePosixPath(file, from: package.directory, platformContext: path)}');
      }
    }
    if (filesToFormat.isNotEmpty) {
      await _formatDartFiles(package, filesToFormat);
    }
    return modifiedFiles;
  }

  /// Runs `dart format` on [files] in [package].
  ///
  /// Replacing [nextVersionPlaceholder] with a (shorter) version can allow
  /// lines that were previously split to fit on one line, which would fail the
  /// format check on the release PR.
  Future<void> _formatDartFiles(RepositoryPackage package, List<File> files) async {
    // The formatter's behavior depends on the package's language version, so
    // make sure it has been resolved.
    if (!await runPubGet(package, processRunner, platform)) {
      printError('Unable to fetch dependencies for ${package.displayName}.');
      throw ToolExit(_kFormatFailed);
    }
    final io.ProcessResult formatResult = await processRunner.run('dart', <String>[
      'format',
      ...files.map((File f) => f.path),
    ], workingDir: package.directory);
    if (formatResult.exitCode != 0) {
      printError('Failed to format files: ${formatResult.stderr}');
      throw ToolExit(_kFormatFailed);
    }
  }

  void _updatePubspec(RepositoryPackage package, Version newVersion) {
    final editablePubspec = YamlEditor(package.pubspecFile.readAsStringSync());
    editablePubspec.update(<String>['version'], newVersion.toString());
    package.pubspecFile.writeAsStringSync(editablePubspec.toString());
  }

  void _updateChangelog(RepositoryPackage package, _ReleaseInfo releaseInfo) {
    final newHeader = '## ${releaseInfo.newVersion}';
    final List<String> newEntries = releaseInfo.changelogs;

    String oldChangelogContent = package.changelogFile.readAsStringSync();
    final newChangelog = StringBuffer();

    // If the changelog starts with ## NEXT, replace it with the new version
    // and append the new entries.
    final nextSection = RegExp(r'^\s*## NEXT[ \t]*(\r?\n)*');
    final Match? match = nextSection.firstMatch(oldChangelogContent);
    if (match != null) {
      final replacement = '$newHeader\n\n${newEntries.join('\n')}\n';
      oldChangelogContent = oldChangelogContent.replaceRange(match.start, match.end, replacement);
      newChangelog.write(oldChangelogContent);
    } else {
      newChangelog.writeln(newHeader);
      newChangelog.writeln();
      newChangelog.writeln(newEntries.join('\n'));
      newChangelog.writeln();
      newChangelog.write(oldChangelogContent);
    }

    package.changelogFile.writeAsStringSync(newChangelog.toString());
  }

  Future<void> _stageAndCommitChanges(
    GitDir git,
    RepositoryPackage package,
    List<File> pendingChangelogFiles, {
    List<File> additionalFiles = const <File>[],
  }) async {
    final List<String> paths = pendingChangelogFiles.map((File f) => f.path).toList();
    final io.ProcessResult rmResult = await git.runCommand(<String>['rm', ...paths]);
    if (rmResult.exitCode != 0) {
      printError('Failed to rm ${paths.join(' ')}: ${rmResult.stderr}');
      throw ToolExit(_kGitFailedToPush);
    }

    final io.ProcessResult addResult = await git.runCommand(<String>[
      'add',
      package.pubspecFile.path,
      package.changelogFile.path,
      ...additionalFiles.map((File f) => f.path),
    ]);
    if (addResult.exitCode != 0) {
      printError('Failed to git add: ${addResult.stderr}');
      throw ToolExit(_kGitFailedToPush);
    }

    final io.ProcessResult commitResult = await git.runCommand(<String>[
      'commit',
      '-m',
      '[${package.displayName}] Prepare for batch release',
    ]);
    if (commitResult.exitCode != 0) {
      printError('Failed to commit: ${commitResult.stderr}');
      throw ToolExit(_kGitFailedToPush);
    }
  }

  Future<void> _pushBranch(GitDir git, String remoteName, String branchName) async {
    print('  Pushing branch $branchName to remote $remoteName...');
    final io.ProcessResult pushResult = await git.runCommand(<String>[
      'push',
      remoteName,
      branchName,
    ]);
    if (pushResult.exitCode != 0) {
      printError('Failed to push to $branchName: ${pushResult.stderr}');
      throw ToolExit(_kGitFailedToPush);
    }
  }
}

/// A data class for processed release information.
class _ReleaseInfo {
  /// Creates a new instance.
  _ReleaseInfo(this.newVersion, this.changelogs);

  /// The new version for the release, or null if there is no version change.
  final Version? newVersion;

  /// The combined changelog entries.
  final List<String> changelogs;
}
