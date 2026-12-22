// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:io';

import 'package:test/test.dart';

/// Runs `bin/summarize_failures.dart` with [args]. Only argument handling is
/// tested here, since anything past it needs the network.
Future<ProcessResult> _run(List<String> args) {
  return Process.run(Platform.resolvedExecutable, <String>[
    'run',
    'bin/summarize_failures.dart',
    ...args,
  ]);
}

void main() {
  test('requires at least one build ID', () async {
    final ProcessResult result = await _run(<String>[]);

    expect(result.exitCode, 1);
    expect(result.stderr, contains('Must specify at least one build ID.'));
  });

  test('rejects --max-lines below 1', () async {
    final ProcessResult result = await _run(<String>['123', '--max-lines', '0']);

    expect(result.exitCode, 1);
    expect(result.stderr, contains('--max-lines must be at least 1.'));
  });

  test('prints usage for --help', () async {
    final ProcessResult result = await _run(<String>['--help']);

    expect(result.exitCode, 0);
    expect(result.stdout, contains('Usage: summarize_failures <build_id>'));
  });
}
