// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:file/file.dart';
import 'package:path/path.dart' as p;
import 'package:yaml/yaml.dart';

/// A line that opts a Dart file out of auto-formatting.
///
/// This was added because Hixie hurts when dealing with what dartfmt does to
/// artisanally-formatted Dart, while Stuart gets really frustrated when
/// dealing with PRs from newer contributors who don't know how to make Dart
/// readable. After much discussion, it was decided that files in the plugins
/// and packages repos that really benefit from hand-formatting (e.g. files
/// with large blobs of hex literals) could be opted-out of the requirement
/// that they be autoformatted, so long as the code's owner was willing to
/// bear the cost of this during code reviews.
/// In the event that code ownership moves to someone who does not hold the
/// same views as the original owner, the pragma can be removed and the file
/// auto-formatted.
const String handFormattedPragma = '// This file is hand-formatted.';

/// Returns a [File] created by appending all but the last item in [components]
/// to [base] as subdirectories, then appending the last as a file.
///
/// Example:
///   childFileWithSubcomponents(rootDir, ['foo', 'bar', 'baz.txt'])
/// creates a File representing /rootDir/foo/bar/baz.txt.
File childFileWithSubcomponents(Directory base, List<String> components) {
  final String basename = components.removeLast();
  return childDirectoryWithSubcomponents(base, components).childFile(basename);
}

/// Returns a [Directory] created by appending everything in [components]
/// to [base] as subdirectories.
///
/// Example:
///   childFileWithSubcomponents(rootDir, ['foo', 'bar'])
/// creates a File representing /rootDir/foo/bar/.
Directory childDirectoryWithSubcomponents(Directory base, List<String> components) {
  var dir = base;
  for (final directoryName in components) {
    dir = dir.childDirectory(directoryName);
  }
  return dir;
}

/// Returns the relative path from [from] to [entity] using [platformContext]
/// as the path context, but always formatting the result as a POSIX path
/// (using forward slashes).
///
/// This is useful for generating paths that will be used in configuration
/// files or command lines that expect POSIX paths, even when running on a
/// platform that uses a different path separator, or for display.
String relativePosixPath(
  FileSystemEntity entity, {
  required Directory from,
  required p.Context platformContext,
}) => p.posix.joinAll(
  platformContext.split(platformContext.relative(entity.absolute.path, from: from.path)),
);

/// Loads the file at [filename], which must contain a YAML list of strings.
///
/// If the file is not found, returns null.
List<String>? loadYamlList(File file) {
  if (!file.existsSync()) {
    return null;
  }
  final String contents = file.readAsStringSync();
  final Object? yaml = loadYaml(contents);
  // Treat an empty or comment-only file as an empty list, to avoid requiring
  // adding an explicit empty list entry to the YAML when no entries are needed.
  if (yaml == null) {
    return [];
  }
  return (yaml as YamlList).toList().cast<String>();
}
