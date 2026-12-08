// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import android.content.Context
import android.util.LongSparseArray
import io.flutter.embedding.engine.plugins.FlutterPlugin.FlutterPluginBinding
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.platform.PlatformViewRegistry
import io.flutter.plugins.videoplayer.platformview.PlatformVideoViewFactory
import io.flutter.plugins.videoplayer.platformview.PlatformViewVideoPlayer
import io.flutter.plugins.videoplayer.texture.TextureVideoPlayer
import io.flutter.view.TextureRegistry
import io.flutter.view.TextureRegistry.SurfaceProducer
import org.junit.Assert
import org.junit.Before
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.ArgumentMatchers
import org.mockito.Mock
import org.mockito.Mockito
import org.mockito.MockitoAnnotations
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class VideoPlayerPluginTest {
    @Mock
    private val mockTextureRegistry: TextureRegistry? = null

    @Mock
    private val mockSurfaceProducer: SurfaceProducer? = null

    @Mock
    private val mockPlatformViewRegistry: PlatformViewRegistry? = null
    private var plugin: VideoPlayerPlugin? = null

    @Before
    fun setUp() {
        MockitoAnnotations.openMocks(this)
        Mockito.`when`<SurfaceProducer?>(mockTextureRegistry!!.createSurfaceProducer())
            .thenReturn(mockSurfaceProducer)
    }

    private fun createMockBinding(): FlutterPluginBinding {
        val binding = Mockito.mock<FlutterPluginBinding>(FlutterPluginBinding::class.java)
        Mockito.`when`<Context?>(binding.getApplicationContext())
            .thenReturn(Mockito.mock<Context?>(Context::class.java))
        Mockito.`when`<TextureRegistry?>(binding.getTextureRegistry())
            .thenReturn(mockTextureRegistry)
        Mockito.`when`<BinaryMessenger?>(binding.getBinaryMessenger())
            .thenReturn(Mockito.mock<BinaryMessenger?>(BinaryMessenger::class.java))
        Mockito.`when`<PlatformViewRegistry?>(binding.getPlatformViewRegistry())
            .thenReturn(mockPlatformViewRegistry)
        return binding
    }

    @get:Throws(Exception::class)
    private val videoPlayers: LongSparseArray<VideoPlayer?>?
        get() {
            val field =
                VideoPlayerPlugin::class.java.getDeclaredField("videoPlayers")
            field.setAccessible(true)
            return field.get(plugin) as LongSparseArray<VideoPlayer?>?
        }

    // This is only a placeholder test and doesn't actually initialize the plugin.
    @Test
    fun initPluginDoesNotThrow() {
        val plugin = VideoPlayerPlugin()
    }

    @Test
    fun registersPlatformVideoViewFactory() {
        plugin = VideoPlayerPlugin()
        plugin!!.onAttachedToEngine(createMockBinding())
        Mockito.verify<PlatformViewRegistry?>(mockPlatformViewRegistry)
            .registerViewFactory(
                ArgumentMatchers.eq<String?>("plugins.flutter.dev/video_player_android"),
                ArgumentMatchers.any<PlatformVideoViewFactory?>(PlatformVideoViewFactory::class.java)
            )
    }

    @Test
    @Throws(Exception::class)
    fun createsPlatformViewVideoPlayer() {
        plugin =
            VideoPlayerPlugin(
                { context: Context?, callbacks: VideoPlayerCallbacks?, asset: VideoAsset?, options: VideoPlayerOptions? ->
                    Mockito.mock<PlatformViewVideoPlayer?>(
                        PlatformViewVideoPlayer::class.java
                    )
                }, null
            )
        plugin!!.onAttachedToEngine(createMockBinding())

        val options =
            CreationOptions(
                "https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4",
                null,
                HashMap<String?, String?>(),
                null,
                null
            )

        val playerId = plugin!!.createForPlatformView(options)

        val videoPlayers = this.videoPlayers
        Assert.assertTrue(videoPlayers!!.get(playerId) is PlatformViewVideoPlayer)
    }

    @Test
    @Throws(Exception::class)
    fun createsTextureVideoPlayer() {
        plugin =
            VideoPlayerPlugin(
                null
            ) { context: Context?, callbacks: VideoPlayerCallbacks?, producer: SurfaceProducer?, asset: VideoAsset?, options: VideoPlayerOptions? ->
                Mockito.mock<TextureVideoPlayer?>(
                    TextureVideoPlayer::class.java
                )
            }
        plugin!!.onAttachedToEngine(createMockBinding())

        val options =
            CreationOptions(
                "https://flutter.github.io/assets-for-api-docs/assets/videos/bee.mp4",
                null,
                HashMap<String?, String?>(),
                null,
                null
            )

        val ids = plugin!!.createForTextureView(options)

        val videoPlayers = this.videoPlayers
        Assert.assertTrue(videoPlayers!!.get(ids.playerId) is TextureVideoPlayer)
    }
}
