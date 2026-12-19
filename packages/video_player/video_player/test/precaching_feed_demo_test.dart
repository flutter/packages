// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

// ignore: avoid_relative_lib_imports
import '../example/lib/precaching_feed_demo.dart';
import 'video_player_test.dart' show FakeVideoPlayerPlatform;

void main() {
  late FakeVideoPlayerPlatform fakeVideoPlayerPlatform;

  setUp(() {
    fakeVideoPlayerPlatform = FakeVideoPlayerPlatform();
    VideoPlayerPlatform.instance = fakeVideoPlayerPlatform;
  });

  testWidgets(
    'PrecachingFeedDemo initializes 1 active controller and precaches look-ahead items without leaks',
    (WidgetTester tester) async {
      await tester.pumpWidget(const MaterialApp(home: PrecachingFeedDemo()));
      await tester.pump();
      await tester.pump();

      // Only page 0 should be initialized via createWithOptions.
      expect(fakeVideoPlayerPlatform.calls.where((String c) => c == 'createWithOptions').length, 1);
      // Look-ahead items #2 and #3 (indices 1 and 2) should be pre-cached.
      expect(fakeVideoPlayerPlatform.precachedDataSources.length, 2);
      expect(
        fakeVideoPlayerPlatform.precachedDataSources.map((DataSource ds) => ds.cacheKey).toList(),
        <String>['feed_video_butterfly_mp4', 'feed_video_bee_hls'],
      );
      expect(find.text('Active Controllers: 1'), findsOneWidget);
      expect(find.text('Platform Support: Yes'), findsOneWidget);
      expect(find.text('#2: Cached'), findsOneWidget);
      expect(find.text('#3: Cached'), findsOneWidget);

      // Tapping Clear Cache calls platform clearCache().
      await tester.tap(find.byKey(const ValueKey<String>('clear_cache_button')));
      await tester.pump();
      await tester.pump();
      expect(fakeVideoPlayerPlatform.calls, contains('clearCache'));

      // Toggling Pre-cache OFF updates switch state.
      await tester.tap(find.byKey(const ValueKey<String>('precache_toggle')));
      await tester.pump();
      final Switch toggle = tester.widget<Switch>(
        find.byKey(const ValueKey<String>('precache_toggle')),
      );
      expect(toggle.value, isFalse);

      // Unmount cleanly and ensure no leaks.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() => Future<void>.delayed(Duration.zero));
      await tester.pumpAndSettle();
      expect(fakeVideoPlayerPlatform.calls, contains('dispose'));
    },
  );

  testWidgets('PrecachingFeedDemo cancels out-of-window in-flight precaches when toggling off', (
    WidgetTester tester,
  ) async {
    final precacheCompleter = Completer<void>();
    fakeVideoPlayerPlatform.precacheCompleter = precacheCompleter;

    await tester.pumpWidget(const MaterialApp(home: PrecachingFeedDemo()));
    await tester.pump();

    expect(fakeVideoPlayerPlatform.precachedDataSources.length, 2);
    expect(find.text('#2: Pre-caching...'), findsOneWidget);
    expect(find.text('#3: Pre-caching...'), findsOneWidget);

    // Toggle off to cancel in-flight precaches.
    await tester.tap(find.byKey(const ValueKey<String>('precache_toggle')));
    await tester.pump();

    expect(fakeVideoPlayerPlatform.cancelledPrecacheDataSources.length, 2);

    // Complete pending futures and unmount cleanly.
    precacheCompleter.complete();
    await tester.pump();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pumpAndSettle();
  });
}
