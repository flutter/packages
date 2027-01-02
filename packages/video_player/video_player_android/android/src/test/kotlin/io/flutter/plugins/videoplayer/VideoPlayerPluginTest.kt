// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import android.content.Context
import android.view.Surface
import androidx.media3.exoplayer.ExoPlayer
import io.flutter.embedding.engine.plugins.FlutterPlugin.FlutterPluginBinding
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.platform.PlatformViewRegistry
import io.flutter.plugins.videoplayer.platformview.PlatformVideoViewFactory
import io.flutter.plugins.videoplayer.platformview.PlatformViewVideoPlayer
import io.flutter.plugins.videoplayer.texture.TextureVideoPlayer
import io.flutter.view.TextureRegistry
import io.flutter.view.TextureRegistry.SurfaceProducer
import org.junit.Assert.assertEquals
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.kotlin.any
import org.mockito.kotlin.eq
import org.mockito.kotlin.mock
import org.mockito.kotlin.mockConstruction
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
    whenever(binding.applicationContext).thenReturn(mock<Context>())
    whenever(binding.textureRegistry).thenReturn(mockTextureRegistry)
    whenever(binding.binaryMessenger).thenReturn(mock<BinaryMessenger>())
    whenever(binding.platformViewRegistry).thenReturn(mockPlatformViewRegistry)
    return binding
  }

  @Test
  fun defaultConstructorDoesNotBindPlayerFactories() {
    val plugin = VideoPlayerPlugin()

    assertNull(plugin.createPlatformViewPlayer)
    assertNull(plugin.createTexturePlayer)
  }

  @Test
  fun registersPlatformVideoViewFactory() {
    val plugin = VideoPlayerPlugin()
    plugin.onAttachedToEngine(createMockBinding())
    verify(mockPlatformViewRegistry)
        .registerViewFactory(
            eq("plugins.flutter.dev/video_player_android"), any<PlatformVideoViewFactory>())
  }

  @Test
  fun createsPlatformViewVideoPlayer() {
    val plugin = VideoPlayerPlugin({ _, _, _, _ -> mock<PlatformViewVideoPlayer>() }, null)
    plugin.onAttachedToEngine(createMockBinding())

    val options =
        CreationOptions(
            "https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4",
            null,
            emptyMap(),
            null,
            null)

    val playerId = plugin.createForPlatformView(options)

    val videoPlayers = plugin.videoPlayers
    assertTrue(videoPlayers.get(playerId) is PlatformViewVideoPlayer)
  }

  @Test
  fun createsTextureVideoPlayer() {
    val plugin = VideoPlayerPlugin(null) { _, _, _, _, _ -> mock<TextureVideoPlayer>() }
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
    assertTrue(videoPlayers.get(ids.playerId) is TextureVideoPlayer)
  }

  @Test
  fun createsPlatformViewVideoPlayerWithDefaultFactory() {
    val plugin = VideoPlayerPlugin()
    plugin.onAttachedToEngine(createMockBinding())

    val options =
        CreationOptions(
            "https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4",
            null,
            emptyMap(),
            null,
            null)
    val mockExoPlayer = mock<ExoPlayer>()

    mockConstruction<ExoPlayer.Builder> { mock, _ ->
          whenever(mock.setTrackSelector(any())).thenReturn(mock)
          whenever(mock.setMediaSourceFactory(any())).thenReturn(mock)
          whenever(mock.build()).thenReturn(mockExoPlayer)
        }
        .use { mockedBuilder ->
          val playerId = plugin.createForPlatformView(options)

          assertEquals(1, mockedBuilder.constructed().size)
          val videoPlayers = plugin.videoPlayers
          assertTrue(videoPlayers[playerId] is PlatformViewVideoPlayer)
          plugin.dispose(playerId)
        }
  }

  @Test
  fun createsTextureVideoPlayerWithDefaultFactory() {
    whenever(mockSurfaceProducer.surface).thenReturn(mock<Surface>())
    val plugin = VideoPlayerPlugin()
    plugin.onAttachedToEngine(createMockBinding())

    val options =
        CreationOptions(
            "https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4",
            null,
            emptyMap(),
            null,
            null)
    val mockExoPlayer = mock<ExoPlayer>()

    mockConstruction<ExoPlayer.Builder> { mock, _ ->
          whenever(mock.setTrackSelector(any())).thenReturn(mock)
          whenever(mock.setMediaSourceFactory(any())).thenReturn(mock)
          whenever(mock.build()).thenReturn(mockExoPlayer)
        }
        .use { mockedBuilder ->
          val ids = plugin.createForTextureView(options)

          assertEquals(1, mockedBuilder.constructed().size)
          val videoPlayers = plugin.videoPlayers
          assertTrue(videoPlayers[ids.playerId] is TextureVideoPlayer)
          plugin.dispose(ids.playerId)
        }
  }
}
