// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

// #docregion precaching-example
/// Pre-caches the initial bytes of a network video to disk without allocating
/// a native player or hardware decoder.
Future<void> precacheVideo(Uri url, {String? cacheKey, int maxCacheBytes = 2 * 1024 * 1024}) async {
  final controller = VideoPlayerController.networkUrl(url, cacheKey: cacheKey);
  try {
    if (controller.isPrecacheSupportAvailable()) {
      await controller.precache(maxCacheBytes: maxCacheBytes);
    }
  } finally {
    await controller.dispose();
  }
}
// #enddocregion precaching-example

enum _PrecacheState { idle, precaching, cached, error }

class _FeedVideoItem {
  const _FeedVideoItem({
    required this.title,
    required this.subtitle,
    required this.uri,
    required this.cacheKey,
  });

  final String title;
  final String subtitle;
  final Uri uri;
  final String cacheKey;
}

/// A TikTok/Reels-style vertical video feed demonstrating disk pre-caching.
class PrecachingFeedDemo extends StatefulWidget {
  /// Creates a [PrecachingFeedDemo] widget.
  const PrecachingFeedDemo({super.key});

  @override
  State<PrecachingFeedDemo> createState() => _PrecachingFeedDemoState();
}

class _PrecachingFeedDemoState extends State<PrecachingFeedDemo> {
  static final List<_FeedVideoItem> _feedItems = <_FeedVideoItem>[
    _FeedVideoItem(
      title: 'Bee (MP4)',
      subtitle: 'Progressive MP4 stream',
      uri: Uri.parse('https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4'),
      cacheKey: 'feed_video_bee_mp4',
    ),
    _FeedVideoItem(
      title: 'Butterfly (MP4)',
      subtitle: 'Progressive MP4 stream',
      uri: Uri.parse('https://flutter.github.io/assets-for-api-docs/assets/videos/butterfly.mp4'),
      cacheKey: 'feed_video_butterfly_mp4',
    ),
    _FeedVideoItem(
      title: 'Bee (HLS)',
      subtitle: 'Adaptive HLS stream',
      uri: Uri.parse('https://flutter.github.io/assets-for-api-docs/assets/videos/hls/bee.m3u8'),
      cacheKey: 'feed_video_bee_hls',
    ),
    _FeedVideoItem(
      title: 'Bipbop 16x9 (HLS)',
      subtitle: 'Adaptive HLS stream',
      uri: Uri.parse(
        'https://devstreaming-cdn.apple.com/videos/streaming/examples/bipbop_16x9/bipbop_16x9_variant.m3u8',
      ),
      cacheKey: 'feed_video_bipbop_16x9',
    ),
    _FeedVideoItem(
      title: 'Bipbop Advanced (HLS)',
      subtitle: 'Adaptive fMP4 HLS stream',
      uri: Uri.parse(
        'https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_fmp4/master.m3u8',
      ),
      cacheKey: 'feed_video_bipbop_adv',
    ),
    _FeedVideoItem(
      title: 'Big Buck Bunny 360p (MP4)',
      subtitle: 'Progressive H.264 MP4 · 1 MB',
      uri: Uri.parse(
        'https://test-videos.co.uk/vids/bigbuckbunny/mp4/h264/360/Big_Buck_Bunny_360_10s_1MB.mp4',
      ),
      cacheKey: 'feed_video_bbb_360p',
    ),
    _FeedVideoItem(
      title: 'Big Buck Bunny 720p (MP4)',
      subtitle: 'Progressive H.264 MP4 · 2 MB',
      uri: Uri.parse(
        'https://test-videos.co.uk/vids/bigbuckbunny/mp4/h264/720/Big_Buck_Bunny_720_10s_2MB.mp4',
      ),
      cacheKey: 'feed_video_bbb_720p',
    ),
    _FeedVideoItem(
      title: 'Big Buck Bunny 1080p (MP4)',
      subtitle: 'Progressive H.264 MP4 · 5 MB',
      uri: Uri.parse(
        'https://test-videos.co.uk/vids/bigbuckbunny/mp4/h264/1080/Big_Buck_Bunny_1080_10s_5MB.mp4',
      ),
      cacheKey: 'feed_video_bbb_1080p',
    ),
    _FeedVideoItem(
      title: 'Jellyfish 360p (MP4)',
      subtitle: 'Progressive H.264 MP4 · 1 MB',
      uri: Uri.parse(
        'https://test-videos.co.uk/vids/jellyfish/mp4/h264/360/Jellyfish_360_10s_1MB.mp4',
      ),
      cacheKey: 'feed_video_jellyfish_360p',
    ),
    _FeedVideoItem(
      title: 'Jellyfish 720p (MP4)',
      subtitle: 'Progressive H.264 MP4 · 2 MB',
      uri: Uri.parse(
        'https://test-videos.co.uk/vids/jellyfish/mp4/h264/720/Jellyfish_720_10s_2MB.mp4',
      ),
      cacheKey: 'feed_video_jellyfish_720p',
    ),
    _FeedVideoItem(
      title: 'Jellyfish 1080p (MP4)',
      subtitle: 'Progressive H.264 MP4 · 5 MB',
      uri: Uri.parse(
        'https://test-videos.co.uk/vids/jellyfish/mp4/h264/1080/Jellyfish_1080_10s_5MB.mp4',
      ),
      cacheKey: 'feed_video_jellyfish_1080p',
    ),
    _FeedVideoItem(
      title: 'Sintel 360p (MP4)',
      subtitle: 'Progressive H.264 MP4 · 1 MB',
      uri: Uri.parse('https://test-videos.co.uk/vids/sintel/mp4/h264/360/Sintel_360_10s_1MB.mp4'),
      cacheKey: 'feed_video_sintel_360p',
    ),
    _FeedVideoItem(
      title: 'Sintel 720p (MP4)',
      subtitle: 'Progressive H.264 MP4 · 2 MB',
      uri: Uri.parse('https://test-videos.co.uk/vids/sintel/mp4/h264/720/Sintel_720_10s_2MB.mp4'),
      cacheKey: 'feed_video_sintel_720p',
    ),
    _FeedVideoItem(
      title: 'Sintel 1080p (MP4)',
      subtitle: 'Progressive H.264 MP4 · 5 MB',
      uri: Uri.parse('https://test-videos.co.uk/vids/sintel/mp4/h264/1080/Sintel_1080_10s_5MB.mp4'),
      cacheKey: 'feed_video_sintel_1080p',
    ),
    _FeedVideoItem(
      title: 'Sintel Trailer (MP4)',
      subtitle: 'Blender Foundation · W3C MP4',
      uri: Uri.parse('https://media.w3.org/2010/05/sintel/trailer.mp4'),
      cacheKey: 'feed_video_sintel_trailer',
    ),
    _FeedVideoItem(
      title: 'Big Buck Bunny Trailer (MP4)',
      subtitle: 'Blender Foundation · W3C MP4',
      uri: Uri.parse('https://media.w3.org/2010/05/bunny/trailer.mp4'),
      cacheKey: 'feed_video_bbb_trailer',
    ),
    _FeedVideoItem(
      title: 'Big Buck Bunny Clip (MP4)',
      subtitle: 'Blender Foundation · W3C MP4',
      uri: Uri.parse('https://media.w3.org/2010/05/bunny/movie.mp4'),
      cacheKey: 'feed_video_bbb_clip',
    ),
    _FeedVideoItem(
      title: 'W3C Sample Movie (MP4)',
      subtitle: 'W3C open test MP4',
      uri: Uri.parse('https://media.w3.org/2010/05/video/movie_300.mp4'),
      cacheKey: 'feed_video_w3c_movie_300',
    ),
    _FeedVideoItem(
      title: 'Big Buck Bunny (HLS)',
      subtitle: 'Mux adaptive HLS test stream',
      uri: Uri.parse('https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8'),
      cacheKey: 'feed_video_mux_bbb_hls',
    ),
    _FeedVideoItem(
      title: 'Tears of Steel (HLS)',
      subtitle: 'Blender Foundation · Adaptive HLS',
      uri: Uri.parse(
        'https://demo.unified-streaming.com/k8s/features/stable/video/tears-of-steel/tears-of-steel.ism/.m3u8',
      ),
      cacheKey: 'feed_video_tears_of_steel_hls',
    ),
  ];

  static const int _lookAheadCount = 2;
  static const int _defaultMaxCacheBytes = 2 * 1024 * 1024;

  late final PageController _pageController;
  VideoPlayerController? _activeController;
  int _currentIndex = 0;
  bool _precacheEnabled = true;
  bool _platformSupportsPrecache = false;
  bool _isInitializing = false;
  String? _activeError;

  final Map<int, _PrecacheState> _precacheStates = <int, _PrecacheState>{};
  final Map<int, int> _initLatenciesMs = <int, int>{};
  final Map<int, VideoPlayerController> _inFlightPrecacheControllers =
      <int, VideoPlayerController>{};

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _checkPlatformSupport();
    _activatePage(0);
  }

  void _checkPlatformSupport() {
    final probe = VideoPlayerController.networkUrl(
      _feedItems.first.uri,
      cacheKey: _feedItems.first.cacheKey,
    );
    _platformSupportsPrecache = probe.isPrecacheSupportAvailable();
    unawaited(probe.dispose());
  }

  Future<void> _activatePage(int index) async {
    final VideoPlayerController? previousController = _activeController;
    _activeController = null;
    if (previousController != null) {
      await previousController.dispose();
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _currentIndex = index;
      _isInitializing = true;
      _activeError = null;
    });

    if (_precacheEnabled && _platformSupportsPrecache) {
      _updatePrecacheWindow(index);
    }

    final _FeedVideoItem item = _feedItems[index];
    final controller = VideoPlayerController.networkUrl(item.uri, cacheKey: item.cacheKey);
    _activeController = controller;

    final stopwatch = Stopwatch()..start();
    try {
      await controller.initialize();
      stopwatch.stop();

      if (!mounted || _activeController != controller) {
        await controller.dispose();
        return;
      }

      await controller.setLooping(true);
      await controller.play();

      if (!mounted || _activeController != controller) {
        return;
      }

      setState(() {
        _isInitializing = false;
        _initLatenciesMs[index] = stopwatch.elapsedMilliseconds;
      });
    } catch (e) {
      stopwatch.stop();
      if (!mounted || _activeController != controller) {
        await controller.dispose();
        return;
      }
      setState(() {
        _isInitializing = false;
        _activeError = e.toString();
      });
    }
  }

  void _updatePrecacheWindow(int currentIndex) {
    final desiredIndices = <int>{};
    for (var offset = 1; offset <= _lookAheadCount; offset++) {
      final int targetIndex = currentIndex + offset;
      if (targetIndex < _feedItems.length) {
        desiredIndices.add(targetIndex);
      }
    }

    // Cancel any in-flight pre-caches outside the look-ahead window.
    final List<int> indicesToCancel = _inFlightPrecacheControllers.keys
        .where((int idx) => !desiredIndices.contains(idx))
        .toList();
    for (final idx in indicesToCancel) {
      final VideoPlayerController? controller = _inFlightPrecacheControllers.remove(idx);
      if (controller != null) {
        unawaited(_cancelAndDisposePrecacheController(idx, controller));
      }
    }

    // Trigger background pre-caching for upcoming videos in the window.
    for (final targetIndex in desiredIndices) {
      final _PrecacheState state = _precacheStates[targetIndex] ?? _PrecacheState.idle;
      if (state == _PrecacheState.idle || state == _PrecacheState.error) {
        unawaited(_precacheIndex(targetIndex));
      }
    }
  }

  Future<void> _cancelAndDisposePrecacheController(
    int index,
    VideoPlayerController controller,
  ) async {
    try {
      await controller.cancelPrecache();
    } catch (_) {
      // Ignore cancellation errors when platform does not support pre-caching.
    } finally {
      await controller.dispose();
      if (mounted && _precacheStates[index] == _PrecacheState.precaching) {
        setState(() {
          _precacheStates[index] = _PrecacheState.idle;
        });
      }
    }
  }

  Future<void> _precacheIndex(int index) async {
    final _FeedVideoItem item = _feedItems[index];
    final tempController = VideoPlayerController.networkUrl(item.uri, cacheKey: item.cacheKey);
    _inFlightPrecacheControllers[index] = tempController;

    if (mounted) {
      setState(() {
        _precacheStates[index] = _PrecacheState.precaching;
      });
    }

    try {
      await tempController.precache(maxCacheBytes: _defaultMaxCacheBytes);
      if (mounted && _inFlightPrecacheControllers[index] == tempController) {
        setState(() {
          _precacheStates[index] = _PrecacheState.cached;
        });
      }
    } catch (_) {
      if (mounted && _inFlightPrecacheControllers[index] == tempController) {
        setState(() {
          _precacheStates[index] = _PrecacheState.error;
        });
      }
    } finally {
      if (_inFlightPrecacheControllers[index] == tempController) {
        _inFlightPrecacheControllers.remove(index);
      }
      await tempController.dispose();
    }
  }

  Future<void> _cancelAllInFlightPrecaches() async {
    final inFlight = Map<int, VideoPlayerController>.from(_inFlightPrecacheControllers);
    _inFlightPrecacheControllers.clear();
    for (final MapEntry<int, VideoPlayerController> entry in inFlight.entries) {
      await _cancelAndDisposePrecacheController(entry.key, entry.value);
    }
  }

  Future<void> _clearCache() async {
    await _cancelAllInFlightPrecaches();
    final cleaner = VideoPlayerController.networkUrl(
      _feedItems[_currentIndex].uri,
      cacheKey: _feedItems[_currentIndex].cacheKey,
    );
    try {
      if (cleaner.isPrecacheSupportAvailable()) {
        await cleaner.clearCache();
      }
    } finally {
      await cleaner.dispose();
    }

    if (!mounted) {
      return;
    }

    setState(() {
      _precacheStates.clear();
      _initLatenciesMs.clear();
    });

    if (_precacheEnabled && _platformSupportsPrecache) {
      _updatePrecacheWindow(_currentIndex);
    }
  }

  void _onTogglePrecache(bool enabled) {
    setState(() {
      _precacheEnabled = enabled;
    });
    if (enabled && _platformSupportsPrecache) {
      _updatePrecacheWindow(_currentIndex);
    } else {
      unawaited(_cancelAllInFlightPrecaches());
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    final VideoPlayerController? active = _activeController;
    _activeController = null;
    if (active != null) {
      unawaited(active.dispose());
    }
    final List<VideoPlayerController> inFlight = _inFlightPrecacheControllers.values.toList();
    _inFlightPrecacheControllers.clear();
    for (final controller in inFlight) {
      unawaited(controller.cancelPrecache().whenComplete(controller.dispose));
    }
    super.dispose();
  }

  String _statusLabel(_PrecacheState state) {
    switch (state) {
      case _PrecacheState.idle:
        return 'Idle';
      case _PrecacheState.precaching:
        return 'Pre-caching...';
      case _PrecacheState.cached:
        return 'Cached';
      case _PrecacheState.error:
        return 'Error';
    }
  }

  Color _statusColor(_PrecacheState state) {
    switch (state) {
      case _PrecacheState.idle:
        return Colors.grey.shade700;
      case _PrecacheState.precaching:
        return Colors.amber.shade700;
      case _PrecacheState.cached:
        return Colors.green.shade700;
      case _PrecacheState.error:
        return Colors.red.shade700;
    }
  }

  Widget _buildHudOverlay() {
    final int? latencyMs = _initLatenciesMs[_currentIndex];
    final activeControllerCount = _activeController == null ? 0 : 1;

    final lookAheadBadges = <Widget>[];
    for (var offset = 1; offset <= _lookAheadCount; offset++) {
      final int idx = _currentIndex + offset;
      if (idx < _feedItems.length) {
        final _PrecacheState state = _precacheStates[idx] ?? _PrecacheState.idle;
        lookAheadBadges.add(
          Chip(
            visualDensity: VisualDensity.compact,
            backgroundColor: _statusColor(state),
            label: Text(
              '#${idx + 1}: ${_statusLabel(state)}',
              style: const TextStyle(color: Colors.white, fontSize: 12),
            ),
          ),
        );
      }
    }

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Text(
                'Pre-cache',
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
              ),
              Switch(
                key: const ValueKey<String>('precache_toggle'),
                value: _precacheEnabled,
                onChanged: _onTogglePrecache,
              ),
              const Spacer(),
              TextButton.icon(
                key: const ValueKey<String>('clear_cache_button'),
                onPressed: _clearCache,
                icon: const Icon(Icons.delete_outline, color: Colors.white, size: 18),
                label: const Text('Clear Cache', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: <Widget>[
              Chip(
                visualDensity: VisualDensity.compact,
                label: Text(
                  latencyMs != null ? 'Init Time: $latencyMs ms' : 'Init Time: -- ms',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              Chip(
                visualDensity: VisualDensity.compact,
                label: Text(
                  'Active Controllers: $activeControllerCount',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              Chip(
                visualDensity: VisualDensity.compact,
                label: Text(
                  'Platform Support: ${_platformSupportsPrecache ? 'Yes' : 'No'}',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
              ...lookAheadBadges,
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFeedPage(int index) {
    final _FeedVideoItem item = _feedItems[index];
    final isCurrent = index == _currentIndex;
    final VideoPlayerController? controller = isCurrent ? _activeController : null;

    return Stack(
      fit: StackFit.expand,
      children: <Widget>[
        ColoredBox(
          color: Colors.black,
          child: Center(
            child: () {
              if (!isCurrent) {
                return const Icon(Icons.play_circle_outline, color: Colors.white54, size: 64);
              }
              if (_activeError != null) {
                return Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Failed to load video:\n$_activeError',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                );
              }
              if (_isInitializing || controller == null || !controller.value.isInitialized) {
                return const CircularProgressIndicator();
              }
              return GestureDetector(
                onTap: () {
                  setState(() {
                    if (controller.value.isPlaying) {
                      unawaited(controller.pause());
                    } else {
                      unawaited(controller.play());
                    }
                  });
                },
                child: AspectRatio(
                  aspectRatio: controller.value.aspectRatio,
                  child: VideoPlayer(controller),
                ),
              );
            }(),
          ),
        ),
        Positioned(
          left: 16,
          right: 16,
          bottom: 24,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                '#${index + 1} ${item.title}',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Text(item.subtitle, style: const TextStyle(color: Colors.white70, fontSize: 13)),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Precaching Feed Demo')),
      body: Stack(
        children: <Widget>[
          PageView.builder(
            key: const ValueKey<String>('precaching_feed_page_view'),
            controller: _pageController,
            scrollDirection: Axis.vertical,
            itemCount: _feedItems.length,
            onPageChanged: (int index) {
              unawaited(_activatePage(index));
            },
            itemBuilder: (BuildContext context, int index) {
              return _buildFeedPage(index);
            },
          ),
          Positioned(top: 12, left: 12, right: 12, child: _buildHudOverlay()),
        ],
      ),
    );
  }
}
