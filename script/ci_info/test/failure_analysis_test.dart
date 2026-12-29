// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:io';

import 'package:ci_info/ci_lib.dart' as ci_lib;
import 'package:ci_info/failure_analysis.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:test/test.dart';

void main() {
  group('extractSignature', () {
    test('handles short lines containing multi-digit numbers', () {
      // Regression test: dedup keys were truncated using the length of the
      // un-normalized line, which threw a RangeError for exactly these lines.
      final List<String> signature = extractSignature(<String>[
        '00:05 +12 -1: my widget test [E]',
        'pkg.FooTest > bar[emulator-5554] FAILED',
      ], 12);

      expect(signature, <String>[
        '00:05 +12 -1: my widget test [E]',
        'pkg.FooTest > bar[emulator-5554] FAILED',
      ]);
    });

    test('strips ANSI codes and prefixes the owning package', () {
      final List<String> signature = extractSignature(<String>[
        '|| Running for packages/camera/camera_android',
        '\x1b[31mcom.example.CameraTest > takePicture FAILED\x1b[0m',
      ], 12);

      expect(signature, <String>[
        '[packages/camera/camera_android] com.example.CameraTest > takePicture FAILED',
      ]);
    });

    test('prefixes a line whenever the owning package changes', () {
      final List<String> signature = extractSignature(<String>[
        '|| Running for packages/foo',
        'Error: foo broke',
        'Error: foo broke again',
        '|| Running for packages/bar',
        'Error: bar broke',
      ], 12);

      expect(signature, <String>[
        '[packages/foo] Error: foo broke',
        'Error: foo broke again',
        '[packages/bar] Error: bar broke',
      ]);
    });

    test('prefers the error over matcher output when trimming to maxLines', () {
      // The matcher line comes first, so only the priority ordering keeps the
      // error line.
      final List<String> signature = extractSignature(<String>[
        '  Actual: <null>',
        'DriverError: Error while reading FlutterDriver result',
      ], 1);

      expect(signature, <String>['DriverError: Error while reading FlutterDriver result']);
    });

    group('Gradle', () {
      const pomUrl =
          'https://us-maven.pkg.dev/artifact-foundry-prod/maven-3p/io/flutter/x86_64_debug/1.0.0-69353cb5/x86_64_debug-1.0.0-69353cb5.pom';
      const executionFailed =
          "Execution failed for task ':app:processDebugNavigationResources' (registered by plugin 'com.android.internal.application').";
      const couldNotResolve = '   > Could not resolve io.flutter:x86_64_debug:1.0.0-69353cb5.';
      const couldNotGet =
          "            > Could not GET '$pomUrl'. Received status code 429 from server: Too Many Requests";
      const shortCouldNotGet =
          "> Could not GET 'https://us-maven.pkg.dev/.../x86_64_debug-1.0.0-69353cb5.pom'. Received status code 429 from server: Too Many Requests";

      // Excerpt from build 8664319592855895393 (android_device_tests_shard_6).
      const rateLimited = <String>[
        '> Task :app:processDebugNavigationResources FAILED',
        '',
        'FAILURE: Build failed with an exception.',
        '',
        '* What went wrong:',
        executionFailed,
        "> Could not resolve all files for configuration ':app:debugRuntimeClasspath'.",
        couldNotResolve,
        '     Required by:',
        "         project ':app'",
        "         > Could not get resource '$pomUrl'.",
        couldNotGet,
        '> There is 1 more failure with an identical cause.',
      ];

      test('shows the HTTP error behind a failed dependency download', () {
        final List<String> signature = extractSignature(rateLimited, 12);

        expect(signature, <String>[
          '> Task :app:processDebugNavigationResources FAILED',
          'FAILURE: Build failed with an exception.',
          executionFailed,
          couldNotResolve.trim(),
          shortCouldNotGet,
        ]);
      });

      test('keeps the HTTP error when trimming to maxLines', () {
        final List<String> signature = extractSignature(rateLimited, 2);

        expect(signature, <String>[executionFailed, shortCouldNotGet]);
      });

      test('shows the same cause once when packages repeat it', () {
        final List<String> signature = extractSignature(<String>[
          '|| Running for packages/foo',
          ...rateLimited,
          '|| Running for packages/bar',
          ...rateLimited,
        ], 12);

        expect(signature.where((String l) => l.contains('status code 429')), hasLength(1));
      });

      test('keeps HTTP errors for different artifacts under a long shared path', () {
        // The two URLs share their first ~130 characters, past the 120-character
        // dedup window, and differ only in the artifact name.
        const sharedPath =
            'https://us-maven.pkg.dev/artifact-foundry-prod/maven-3p/androidx/lifecycle/lifecycle-common-java8-and-more';
        const commonJava8 =
            "> Could not HEAD '$sharedPath/2.7.0/lifecycle-common-java8-2.7.0.pom'. Received status code 429 from server: Too Many Requests";
        const process =
            "> Could not HEAD '$sharedPath/2.7.0/lifecycle-process-2.7.0.pom'. Received status code 429 from server: Too Many Requests";

        final List<String> signature = extractSignature(<String>[commonJava8, process], 12);

        expect(signature, <String>[
          "> Could not HEAD 'https://us-maven.pkg.dev/.../lifecycle-common-java8-2.7.0.pom'. Received status code 429 from server: Too Many Requests",
          "> Could not HEAD 'https://us-maven.pkg.dev/.../lifecycle-process-2.7.0.pom'. Received status code 429 from server: Too Many Requests",
        ]);
      });

      test('shows a JDK mismatch', () {
        const compileGroovyFailed = "Execution failed for task ':gradle:compileGroovy'.";
        const jdkMismatch =
            "> BUG! exception in phase 'semantic analysis' ...  Unsupported class file major version";

        final List<String> signature = extractSignature(<String>[
          '* What went wrong:',
          compileGroovyFailed,
          jdkMismatch,
        ], 12);

        expect(signature, <String>[compileGroovyFailed, jdkMismatch]);
      });

      test('still keeps compile errors', () {
        const javacError =
            '/b/s/w/ir/x/w/packages/packages/foo/android/src/main/java/Foo.java:12: error: cannot find symbol';
        const javacFailed = "Execution failed for task ':foo:compileDebugJavaWithJavac'.";

        final List<String> signature = extractSignature(<String>[
          javacError,
          'FAILURE: Build failed with an exception.',
          '* What went wrong:',
          javacFailed,
        ], 2);

        expect(signature, <String>[javacError, javacFailed]);
      });
    });

    test('dedups lines that differ only in digits', () {
      final List<String> signature = extractSignature(<String>[
        'Error: timed out after 100ms',
        'Error: timed out after 250ms',
      ], 12);

      expect(signature, <String>['Error: timed out after 100ms']);
    });

    test('ignores noise', () {
      // Both lines match the `Error: ` signal pattern; only the noise filter
      // drops the first one.
      final List<String> signature = extractSignature(<String>[
        'Error: Foo is deprecated',
        'Error: something actually broke',
      ], 12);

      expect(signature, <String>['Error: something actually broke']);
    });

    test('keeps "Failing tests:" entries with POSIX and Windows paths', () {
      const posix = '/b/s/w/ir/x/w/packages/packages/foo/test/foo_test.dart: does the thing';
      const windows = r'C:\b\s\w\ir\x\w\packages\packages\foo\test\foo_test.dart: does the thing';

      expect(extractSignature(<String>[posix], 12), <String>[posix]);
      expect(extractSignature(<String>[windows], 12), <String>[windows]);
    });

    test('respects maxLines', () {
      final List<String> signature = extractSignature(<String>[
        '00:01 +1 -1: a [E]',
        '00:02 +1 -2: b [E]',
        '00:03 +1 -3: c [E]',
      ], 2);

      expect(signature, <String>['00:01 +1 -1: a [E]', '00:02 +1 -2: b [E]']);
    });

    test('returns no lines when nothing matches', () {
      final List<String> signature = extractSignature(<String>['all good'], 12);

      expect(signature, isEmpty);
    });
  });

  group('extractErrorPackages', () {
    test('ignores ANSI color codes', () {
      expect(
        extractErrorPackages(<String>[
          '\x1b[31mThe following packages had errors:\x1b[0m',
          '\x1b[31m  packages/foo:\x1b[0m',
          '\x1b[31m      Missing CHANGELOG change\x1b[0m',
          '',
        ]),
        <String>['packages/foo (Missing CHANGELOG change)'],
      );
    });

    test('parses packages and indented reasons', () {
      expect(
        extractErrorPackages(<String>[
          'noise',
          'The following packages had errors:',
          '  packages/foo:',
          '      Missing CHANGELOG change',
          '  packages/bar',
          '',
          'packages/ignored',
        ]),
        <String>['packages/foo (Missing CHANGELOG change)', 'packages/bar'],
      );
    });
  });

  group('extractHang', () {
    test('reports the last package and activity', () {
      final List<String> hang = extractHang(<String>[
        '[1:02] Running for packages/video_player/video_player',
        '00:10 +3: plays video',
        '100:10 +4: seeks video',
        'still waiting...',
      ], 12);

      expect(hang, <String>[
        'last package: packages/video_player/video_player',
        'last activity: [1:02] Running for packages/video_player/video_player',
        'last activity: 00:10 +3: plays video',
        'last activity: 100:10 +4: seeks video',
        'log ends: still waiting...',
      ]);
    });

    test('truncates long final lines', () {
      final List<String> hang = extractHang(<String>['x' * 500], 12);

      expect(hang.last, 'log ends: ${'x' * 200}');
    });

    test('keeps the newest lines when trimming to maxLines', () {
      final List<String> hang = extractHang(<String>[
        '00:01 +1: a',
        '00:02 +2: b',
        '00:03 +3: c',
        'tail 1',
        'tail 2',
      ], 2);

      expect(hang, <String>['last package: ?', 'log ends: tail 2']);
    });
  });

  group('step selection', () {
    final build = <String, dynamic>{
      'status': 'INFRA_FAILURE',
      'steps': <Map<String, dynamic>>[
        <String, dynamic>{'name': 'run tests', 'status': 'FAILURE'},
        <String, dynamic>{'name': 'run tests|shard 1', 'status': 'FAILURE'},
        <String, dynamic>{'name': 'run tests|shard 2', 'status': 'SUCCESS'},
        <String, dynamic>{
          'name': 'native tests',
          'status': 'CANCELED',
          'logs': <Map<String, dynamic>>[
            <String, dynamic>{'name': 'stdout'},
          ],
        },
        <String, dynamic>{
          'name': 'reset XCode',
          'status': 'CANCELED',
          'logs': <Map<String, dynamic>>[],
        },
      ],
    };

    test('failedLeafSteps skips parents of failed steps', () {
      expect(failedLeafSteps(build).map((Map<String, dynamic> s) => s['name']), <String>[
        'run tests|shard 1',
      ]);
    });

    test('hungLeafSteps only returns canceled steps with stdout', () {
      expect(hungLeafSteps(build).map((Map<String, dynamic> s) => s['name']), <String>[
        'native tests',
      ]);
    });

    test('hungLeafSteps ignores successful builds', () {
      expect(hungLeafSteps(<String, dynamic>{...build, 'status': 'SUCCESS'}), isEmpty);
    });
  });

  group('buildMinutes', () {
    test('handles nanosecond timestamps', () {
      expect(
        buildMinutes(<String, dynamic>{
          'startTime': '2026-09-24T18:00:00.123456789Z',
          'endTime': '2026-09-24T18:30:00.987654321Z',
        }),
        30,
      );
    });

    test('returns null when a time is missing or invalid', () {
      expect(buildMinutes(<String, dynamic>{'startTime': 'x'}), isNull);
      expect(buildMinutes(<String, dynamic>{'startTime': 'x', 'endTime': 'y'}), isNull);
    });
  });

  group('analyzeSteps', () {
    late Directory tempCache;

    setUp(() {
      tempCache = Directory.systemTemp.createTempSync('ci_info_test_');
      ci_lib.cacheDirOverride = tempCache.path;
    });

    tearDown(() {
      ci_lib.cacheDirOverride = null;
      tempCache.deleteSync(recursive: true);
    });

    Map<String, dynamic> stdoutLog(String name) => <String, dynamic>{
      'name': 'stdout',
      'viewUrl': 'https://logs.chromium.org/logs/$name/stdout',
    };

    /// Serves each log by the name in its URL, or a 404 for unknown names.
    MockClient logServer(Map<String, (int, String)> logs) {
      return MockClient((http.Request request) async {
        final String name = request.url.pathSegments[1];
        final (int status, String body) = logs[name] ?? (404, '');
        return http.Response(body, status);
      });
    }

    test('summarizes failed and hung steps', () async {
      final build = <String, dynamic>{
        'status': 'INFRA_FAILURE',
        'steps': <Map<String, dynamic>>[
          <String, dynamic>{
            'name': 'unit tests',
            'status': 'FAILURE',
            'logs': <Map<String, dynamic>>[stdoutLog('unit')],
          },
          <String, dynamic>{
            'name': 'native tests',
            'status': 'CANCELED',
            'logs': <Map<String, dynamic>>[stdoutLog('native')],
          },
        ],
      };

      final List<Map<String, dynamic>> steps = await analyzeSteps(
        '1',
        build,
        12,
        client: logServer(<String, (int, String)>{
          'unit': (
            200,
            '00:05 +1 -1: my test [E]\r\nThe following packages had errors:\r\n  packages/foo\r\n',
          ),
          'native': (200, '|| Running for packages/bar\n00:01 +1: still going'),
        }),
      );

      expect(steps, hasLength(2));
      expect(steps[0]['kind'], 'failed');
      expect(steps[0]['signature'], <String>['00:05 +1 -1: my test [E]']);
      expect(steps[0]['error_packages'], <String>['packages/foo']);
      expect(steps[1]['kind'], 'hung');
      expect(steps[1]['signature'], contains('last package: packages/bar'));
    });

    test('reports a failed log fetch on its step and keeps the other steps', () async {
      final build = <String, dynamic>{
        'status': 'FAILURE',
        'steps': <Map<String, dynamic>>[
          <String, dynamic>{
            'name': 'broken',
            'status': 'FAILURE',
            'logs': <Map<String, dynamic>>[stdoutLog('broken')],
          },
          <String, dynamic>{
            'name': 'unit tests',
            'status': 'FAILURE',
            'logs': <Map<String, dynamic>>[stdoutLog('unit')],
          },
        ],
      };

      final List<Map<String, dynamic>> steps = await analyzeSteps(
        '1',
        build,
        12,
        client: logServer(<String, (int, String)>{
          // 500 on every attempt, so the retries give up.
          'broken': (500, 'Internal Server Error'),
          'unit': (200, '00:05 +1 -1: my test [E]'),
        }),
      );

      expect(steps[0]['error'], allOf(contains('could not fetch the log'), contains('HTTP 500')));
      expect(steps[1]['signature'], <String>['00:05 +1 -1: my test [E]']);
    });

    test('reports missing and inaccessible logs', () async {
      final build = <String, dynamic>{
        'status': 'FAILURE',
        'steps': <Map<String, dynamic>>[
          <String, dynamic>{
            'name': 'purged',
            'status': 'FAILURE',
            'logs': <Map<String, dynamic>>[stdoutLog('purged')],
          },
          <String, dynamic>{
            'name': 'private',
            'status': 'FAILURE',
            'logs': <Map<String, dynamic>>[stdoutLog('private')],
          },
          <String, dynamic>{
            'name': 'cleanup',
            'status': 'FAILURE',
            'logs': <Map<String, dynamic>>[
              <String, dynamic>{'name': 'json.output'},
            ],
          },
        ],
      };

      final List<Map<String, dynamic>> steps = await analyzeSteps(
        '1',
        build,
        12,
        client: logServer(<String, (int, String)>{'private': (403, '')}),
      );

      expect(steps.map((Map<String, dynamic> s) => s['error']), <Object>[
        contains('purged'),
        contains('inaccessible'),
        contains('no stdout log'),
      ]);
    });

    test('falls back to the log tail without ANSI codes', () async {
      final build = <String, dynamic>{
        'status': 'FAILURE',
        'steps': <Map<String, dynamic>>[
          <String, dynamic>{
            'name': 'mystery',
            'status': 'FAILURE',
            'logs': <Map<String, dynamic>>[stdoutLog('mystery')],
          },
        ],
      };

      final List<Map<String, dynamic>> steps = await analyzeSteps(
        '1',
        build,
        2,
        client: logServer(<String, (int, String)>{
          'mystery': (200, 'one\n\x1b[33mtwo\x1b[0m\nthree'),
        }),
      );

      expect(steps.single['signature'], <String>['two', 'three']);
      expect(steps.single['signature_is_fallback'], isTrue);
    });
  });

  group('renderBuildSummary', () {
    Map<String, dynamic> build(List<Map<String, dynamic>> steps) => <String, dynamic>{
      'id': '123',
      'status': 'FAILURE',
      'builder': 'Linux_android custom_package_tests master',
      'number': 42,
      'minutes': 12,
      'url': 'https://ci.chromium.org/b/123',
      'summary': 'Tasks failed: custom tests',
      'steps': steps,
    };

    Map<String, dynamic> step(
      String kind, {
      Map<String, dynamic> extra = const <String, dynamic>{},
    }) => <String, dynamic>{
      'step': 'Run package tests|$kind step',
      'kind': kind,
      'error_packages': <String>[],
      'signature': <String>['some line'],
      'log_lines': 10,
      'cached_log': '/tmp/cache/log',
      ...extra,
    };

    test('renders the header and a failed step', () {
      expect(
        renderBuildSummary(
          build(<Map<String, dynamic>>[
            step(
              'failed',
              extra: <String, dynamic>{
                'error_packages': <String>['packages/pigeon'],
              },
            ),
          ]),
        ),
        'BUILD 123  FAILURE  Linux_android custom_package_tests master #42  (12 min)\n'
        '  https://ci.chromium.org/b/123\n'
        '  summary: Tasks failed: custom tests\n'
        '\n'
        '  FAILED STEP: Run package tests|failed step\n'
        '    packages with errors:\n'
        '      - packages/pigeon\n'
        '    signature (10 line log):\n'
        '      some line\n'
        '    cached log: /tmp/cache/log\n'
        '\n',
      );
    });

    test('labels a fallback signature', () {
      expect(
        renderBuildSummary(
          build(<Map<String, dynamic>>[
            step('failed', extra: <String, dynamic>{'signature_is_fallback': true}),
          ]),
        ),
        contains('    log tail (no known pattern matched) (10 line log):\n'),
      );
    });

    test('shows a step error instead of its signature', () {
      final String text = renderBuildSummary(
        build(<Map<String, dynamic>>[
          <String, dynamic>{
            'step': 'cleanup',
            'kind': 'failed',
            'error': 'could not fetch the log: boom',
          },
        ]),
      );

      expect(text, contains('    could not fetch the log: boom\n'));
      expect(text, isNot(contains('signature')));
    });

    test('explains a hung step', () {
      final String text = renderBuildSummary(build(<Map<String, dynamic>>[step('hung')]));

      expect(text, contains('most likely hit its execution timeout'));
      expect(text, isNot(contains('probably just cleanup')));
      expect(text, contains('    where it stopped (10 line log):\n'));
    });

    test('says the failed step is cleanup when a step also hung', () {
      final String text = renderBuildSummary(
        build(<Map<String, dynamic>>[step('failed'), step('hung')]),
      );

      expect(text, contains('probably just cleanup'));
    });

    test('notes when there are no failing steps', () {
      expect(
        renderBuildSummary(build(<Map<String, dynamic>>[])),
        contains('(no failing step with logs'),
      );
    });

    test('explains builds without failing steps by their status', () {
      String render(String status) => renderBuildSummary(<String, dynamic>{
        ...build(<Map<String, dynamic>>[]),
        'status': status,
      });

      expect(render('SUCCESS'), contains('(the build passed; nothing to summarize)'));
      expect(render('CANCELED'), contains('(the build was canceled before any step failed'));
      expect(render('STARTED'), contains('(the build is still running'));
      expect(render('SCHEDULED'), contains('(the build is still running'));
      expect(render('SUCCESS'), isNot(contains('infra failure')));
    });
  });
}
