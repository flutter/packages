// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:convert';
import 'dart:io';

import 'package:args/args.dart';
import 'package:ci_info/ci_lib.dart' as ci_lib;
import 'package:ci_info/failure_analysis.dart';
import 'package:http/http.dart' as http;

const String _maxLinesOption = 'max-lines';
const String _jsonFlag = 'json';
const String _helpFlag = 'help';

Future<Map<String, dynamic>> _summarize(
  String buildId,
  int maxLines, {
  required http.Client client,
}) async {
  final Map<String, dynamic> build = await ci_lib.getBuild(buildId, buildFields, client: client);
  final Map<String, dynamic> builder =
      build['builder'] as Map<String, dynamic>? ?? <String, dynamic>{};

  return <String, dynamic>{
    'id': buildId,
    'number': build['number'],
    'status': build['status'],
    'builder': ci_lib.stringField(builder, 'builder'),
    'url': ci_lib.miloBuildUrl(
      ci_lib.stringField(builder, 'project', defaultValue: 'flutter'),
      ci_lib.stringField(builder, 'bucket', defaultValue: 'prod'),
      ci_lib.stringField(builder, 'builder'),
      build['number'] as int?,
      buildId,
    ),
    'summary': ci_lib
        .stringField(build, 'summaryMarkdown', defaultValue: '')
        .replaceAll(RegExp(r'[\r\n]+'), ' ')
        .trim(),
    'minutes': buildMinutes(build)?.round(),
    'steps': await analyzeSteps(buildId, build, maxLines, client: client),
  };
}

Future<void> main(List<String> args) async {
  final parser = ArgParser()
    ..addOption(_maxLinesOption, defaultsTo: '12', help: 'Signature lines per step.')
    ..addFlag(_jsonFlag, help: 'Output as JSON.')
    ..addFlag(_helpFlag, abbr: 'h', negatable: false, help: 'Print usage information.');

  final ArgResults parsedArgs;
  final int maxLines;
  try {
    parsedArgs = parser.parse(args);
    if (parsedArgs[_helpFlag] as bool) {
      print('Usage: summarize_failures <build_id> [<build_id> ...] [options]\n');
      print(parser.usage);
      return;
    }
    if (parsedArgs.rest.isEmpty) {
      throw const FormatException('Must specify at least one build ID.');
    }
    maxLines = int.parse(parsedArgs[_maxLinesOption] as String);
    if (maxLines < 1) {
      throw const FormatException('--$_maxLinesOption must be at least 1.');
    }
  } on FormatException catch (e) {
    stderr.writeln('Error: ${e.message}');
    stderr.writeln(parser.usage);
    exit(1);
  }

  // One client for every request, so connections are reused.
  final client = http.Client();
  final results = <Map<String, dynamic>>[];
  try {
    for (final String buildId in parsedArgs.rest) {
      try {
        results.add(await _summarize(buildId, maxLines, client: client));
      } on Exception catch (e) {
        stderr.writeln('BUILD $buildId: failed to summarize: $e');
        // Keep the build in the JSON output too, so callers can see which
        // builds couldn't be summarized and why.
        results.add(<String, dynamic>{'id': buildId, 'error': '$e'});
        // Keep going so the other builds are still summarized, but report the
        // failure to callers.
        exitCode = 1;
      }
    }
  } finally {
    client.close();
  }

  if (parsedArgs[_jsonFlag] as bool) {
    print(jsonEncode(results));
  } else {
    // Builds that couldn't be summarized were already reported on stderr.
    for (final Map<String, dynamic> result in results.where(
      (Map<String, dynamic> r) => !r.containsKey('error'),
    )) {
      stdout.write(renderBuildSummary(result));
    }
  }
}
