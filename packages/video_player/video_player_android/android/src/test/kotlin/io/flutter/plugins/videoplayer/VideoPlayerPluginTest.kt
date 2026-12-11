// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import android.content.Context
import io.flutter.embedding.engine.plugins.FlutterPlugin.FlutterPluginBinding
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.platform.PlatformViewRegistry
import io.flutter.plugins.videoplayer.platformview.PlatformViewVideoPlayer
import io.flutter.plugins.videoplayer.texture.TextureVideoPlayer
import io.flutter.view.TextureRegistry
import io.flutter.view.TextureRegistry.SurfaceProducer
import org.junit.Assert
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.kotlin.any
import org.mockito.kotlin.eq
import org.mockito.kotlin.mock
import org.mockito.kotlin.verify
import org.mockito.kotlin.whenever
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class VideoPlayerPluginTest {
  private val mockTextureRegistry: TextureRegistry = mock()

  private val mockSurfaceProducer: SurfaceProducer = mock()

  private val mockPlatformViewRegistry: PlatformViewRegistry = mock()

  @Before
  fun setUp() {
    whenever(mockTextureRegistry.createSurfaceProducer()).thenReturn(mockSurfaceProducer)
  }

  private fun createMockBinding(): FlutterPluginBinding {
    val binding = mock<FlutterPluginBinding>()
    whenever(binding.getApplicationContext()).thenReturn(mock<Context>())
    whenever(binding.getTextureRegistry()).thenReturn(mockTextureRegistry)
    whenever(binding.getBinaryMessenger()).thenReturn(mock<BinaryMessenger>())
    whenever(binding.getPlatformViewRegistry()).thenReturn(mockPlatformViewRegistry)
    return binding
  }

  @Test
  fun registersPlatformVideoViewFactory() {
    val plugin = VideoPlayerPlugin()
    plugin.onAttachedToEngine(createMockBinding())
    verify(mockPlatformViewRegistry)
        .registerViewFactory(eq("plugins.flutter.dev/video_player_android"), any())
  }

  @Test
  fun createsPlatformViewVideoPlayer() {
    val plugin =
        VideoPlayerPlugin(
            {
                context: Context?,
                callbacks: VideoPlayerCallbacks?,
                asset: VideoAsset?,
                options: VideoPlayerOptions? ->
              mock<PlatformViewVideoPlayer>()
            },
            null)
    plugin.onAttachedToEngine(createMockBinding())

    val options =
        CreationOptions(
            "https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4",
            null,
            emptyMap(),
            null,
            null)

    val playerId = plugin!!.createForPlatformView(options)

    val videoPlayers = plugin.videoPlayers
    Assert.assertTrue(videoPlayers!!.get(playerId) is PlatformViewVideoPlayer)
  }

  @Test
  fun createsTextureVideoPlayer() {
    val plugin =
        VideoPlayerPlugin(null) {
            context: Context?,
            callbacks: VideoPlayerCallbacks?,
            producer: SurfaceProducer?,
            asset: VideoAsset?,
            options: VideoPlayerOptions? ->
          mock<TextureVideoPlayer>()
        }
    plugin.onAttachedToEngine(createMockBinding())

    val options =
        CreationOptions(
            "https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4",
            null,
            emptyMap(),
            null,
            null)

    val ids = plugin.createForTextureView(options)

    val videoPlayers = plugin.videoPlayers
    Assert.assertTrue(videoPlayers!!.get(ids.playerId) is TextureVideoPlayer)
  }
}
