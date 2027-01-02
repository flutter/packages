// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

/// Returns true for repository-level paths of files that could affect *any*
/// CI-related commands.
///
/// The assumption should be that changing any of these files requires running
/// all tests in CI to avoid submarine breakage. This is intentionally overbroad
/// (e.g., changing a specific command implementation in script/tool/ won't
/// actually affect other commands) because it's better to err on the side of
/// running too many tests than to miss breakage.
bool isRepoLevelCriticalCIFile(String path) {
  const specialFiles = <String>[
    '.ci.yaml', // LUCI config.
    '.repo_tool_config.yaml', // Config for this tool.
  ];
  const specialDirectories = <String>[
    '.ci/', // Support files for CI.
    'script/', // This tool.
  ];
  // Directory entries must end with / to avoid over-matching, since the
  // check below is done via string prefixing.
  assert(specialDirectories.every((String dir) => dir.endsWith('/')));

  return specialFiles.contains(path) ||
      specialDirectories.any((String dir) => path.startsWith(dir));
}

/// Returns true for repository-level paths of files that do not affect *any*
/// code-related commands (example builds, Dart analysis, native code analysis,
/// native tests, Dart tests, etc.) for use in command-ignored-files lists for
/// commands that are only affected by package code.
bool isRepoLevelNonCodeImpactingFile(String path) {
  return <String>[
        'AUTHORS',
        'CONTRIBUTING.md',
        'LICENSE',
        'README.md',
        'SUGGESTED_REVIEWERS.md',
        'AGENTS.md',
        // This deliberate lists specific files rather than excluding the whole
        // .github directory since it's better to have false negatives than to
        // accidentally skip tests if something is later added to the directory
        // that could affect packages.
        '.github/PULL_REQUEST_TEMPLATE.md',
        '.github/dependabot.yml',
        '.github/labeler.yml',
        '.github/post_merge_labeler.yml',
      ].contains(path) ||
      // This directory contains github action workflow files, and the package
      // repository does not use github actions for tests.
      path.startsWith('.github/workflows/') ||
      // This directory only affects automated code reviews, so cannot affect
      // any package tests.
      path.startsWith('.gemini/');
}

/// Returns true for native (non-Dart) code files, for use in command-ignored-
/// files lists for commands that aren't affected by native code (e.g., Dart
/// analysis and unit tests).
bool isNativeCodeFile(String path) {
  return path.endsWith('.c') ||
      path.endsWith('.cc') ||
      path.endsWith('.cpp') ||
      path.endsWith('.h') ||
      path.endsWith('.m') ||
      path.endsWith('.swift') ||
      path.endsWith('.java') ||
      path.endsWith('.kt');
}

/// Returns true for package-level human-focused support files, for use in
/// command-ignored-files lists for commands that aren't affected by files that
/// aren't used in any builds.
///
/// This must *not* include metadata files that do affect builds, such as
/// pubspec.yaml.
bool isPackageSupportFile(String path) {
  return path.endsWith('/AUTHORS') ||
      path.endsWith('/CHANGELOG.md') ||
      path.endsWith('/CONTRIBUTING.md') ||
      path.endsWith('/README.md') ||
      path.endsWith('/AGENTS.md');
}
