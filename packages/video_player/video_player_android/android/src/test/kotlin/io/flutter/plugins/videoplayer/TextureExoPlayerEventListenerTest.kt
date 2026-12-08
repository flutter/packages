// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import androidx.media3.common.Format
import androidx.media3.common.Player
import androidx.media3.common.VideoSize
import androidx.media3.exoplayer.ExoPlayer
import io.flutter.plugins.videoplayer.texture.TextureExoPlayerEventListener
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.Mock
import org.mockito.Mockito
import org.mockito.junit.MockitoJUnit
import org.mockito.junit.MockitoRule
import org.robolectric.RobolectricTestRunner

/**
 * Unit tests for [TextureExoPlayerEventListener].
 * 
 * 
 * This test suite *narrowly verifies* that the events emitted by the underlying [ ] instance are translated to the callback interface we expect
 * ([VideoPlayerCallbacks] and/or interface with the player instance as expected).
 */
@RunWith(RobolectricTestRunner::class)
class TextureExoPlayerEventListenerTest {
    @Mock
    private val mockExoPlayer: ExoPlayer? = null

    @Mock
    private val mockCallbacks: VideoPlayerCallbacks? = null

    @Rule
    var initRule: MockitoRule = MockitoJUnit.rule()

    @Test
    fun onPlaybackStateChangedReadySendInitialized_whenSurfaceProducerHandlesCropAndRotation() {
        val eventListener =
            TextureExoPlayerEventListener(mockExoPlayer!!, mockCallbacks!!, true)
        val size = VideoSize(800, 400, 0f)
        Mockito.`when`<VideoSize?>(mockExoPlayer.getVideoSize()).thenReturn(size)
        Mockito.`when`<Long?>(mockExoPlayer.getDuration()).thenReturn(10L)

        eventListener.onPlaybackStateChanged(Player.STATE_READY)
        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks).onInitialized(800, 400, 10L, 0)
    }

    @Test
    fun onPlaybackStateChangedReadySendInitializedWithRotationCorrectionAndWidthAndHeightSwap_whenSurfaceProducerDoesNotHandleCropAndRotation() {
        val eventListener =
            TextureExoPlayerEventListener(mockExoPlayer!!, mockCallbacks!!, false)
        val size = VideoSize(800, 400, 0f)
        val rotationCorrection = 90
        val videoFormat = Format.Builder().setRotationDegrees(rotationCorrection).build()

        Mockito.`when`<VideoSize?>(mockExoPlayer.getVideoSize()).thenReturn(size)
        Mockito.`when`<Long?>(mockExoPlayer.getDuration()).thenReturn(10L)
        Mockito.`when`<Format?>(mockExoPlayer.getVideoFormat()).thenReturn(videoFormat)

        eventListener.onPlaybackStateChanged(Player.STATE_READY)
        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks)
            .onInitialized(800, 400, 10L, rotationCorrection)
    }

    @Test
    fun onPlaybackStateChangedReadyInPortraitMode90DegreesDoesNotSwapWidthAndHeight_whenSurfaceProducerHandlesCropAndRotation() {
        val eventListener =
            TextureExoPlayerEventListener(mockExoPlayer!!, mockCallbacks!!, true)
        val size = VideoSize(800, 400, 0f)

        Mockito.`when`<VideoSize?>(mockExoPlayer.getVideoSize()).thenReturn(size)
        Mockito.`when`<Long?>(mockExoPlayer.getDuration()).thenReturn(10L)

        eventListener.onPlaybackStateChanged(Player.STATE_READY)
        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks).onInitialized(800, 400, 10L, 0)
    }

    @Test
    fun onPlaybackStateChangedReadyInPortraitMode90DegreesSwapWidthAndHeight_whenSurfaceProducerDoesNotHandleCropAndRotation() {
        val eventListener =
            TextureExoPlayerEventListener(mockExoPlayer!!, mockCallbacks!!, false)
        val size = VideoSize(800, 400, 0f)
        val rotationCorrection = 90
        val videoFormat = Format.Builder().setRotationDegrees(rotationCorrection).build()

        Mockito.`when`<VideoSize?>(mockExoPlayer.getVideoSize()).thenReturn(size)
        Mockito.`when`<Long?>(mockExoPlayer.getDuration()).thenReturn(10L)
        Mockito.`when`<Format?>(mockExoPlayer.getVideoFormat()).thenReturn(videoFormat)

        eventListener.onPlaybackStateChanged(Player.STATE_READY)
        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks).onInitialized(800, 400, 10L, 90)
    }

    @Test
    fun onPlaybackStateChangedReadyInPortraitMode270DegreesDoesNotSwapWidthAndHeight_whenSurfaceProducerHandlesCropAndRotation() {
        val eventListener =
            TextureExoPlayerEventListener(mockExoPlayer!!, mockCallbacks!!, true)
        val size = VideoSize(800, 400, 0f)
        Mockito.`when`<VideoSize?>(mockExoPlayer.getVideoSize()).thenReturn(size)
        Mockito.`when`<Long?>(mockExoPlayer.getDuration()).thenReturn(10L)

        eventListener.onPlaybackStateChanged(Player.STATE_READY)
        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks).onInitialized(800, 400, 10L, 0)
    }

    @Test
    fun onPlaybackStateChangedReadyInPortraitMode270DegreesDoesNotSwapWidthAndHeight_whenSurfaceProducerDoesNotHandleCropAndRotation() {
        val eventListener =
            TextureExoPlayerEventListener(mockExoPlayer!!, mockCallbacks!!, false)
        val size = VideoSize(800, 400, 0f)
        val rotationCorrection = 270
        val videoFormat = Format.Builder().setRotationDegrees(rotationCorrection).build()

        Mockito.`when`<VideoSize?>(mockExoPlayer.getVideoSize()).thenReturn(size)
        Mockito.`when`<Long?>(mockExoPlayer.getDuration()).thenReturn(10L)
        Mockito.`when`<Format?>(mockExoPlayer.getVideoFormat()).thenReturn(videoFormat)

        eventListener.onPlaybackStateChanged(Player.STATE_READY)
        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks).onInitialized(800, 400, 10L, 270)
    }

    @Test
    fun onPlaybackStateChangedReadyScalesWidthByPixelAspectRatio_whenContentIsAnamorphic() {
        val eventListener =
            TextureExoPlayerEventListener(mockExoPlayer!!, mockCallbacks!!, true)
        // Anamorphic content: 1080x720 coded pixels with a 3:8 pixel aspect ratio displays as 405x720.
        val size = VideoSize(1080, 720, 0.375f)
        Mockito.`when`<VideoSize?>(mockExoPlayer.getVideoSize()).thenReturn(size)
        Mockito.`when`<Long?>(mockExoPlayer.getDuration()).thenReturn(10L)

        eventListener.onPlaybackStateChanged(Player.STATE_READY)
        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks).onInitialized(405, 720, 10L, 0)
    }

    @Test
    fun onPlaybackStateChangedReadyDoesNotScaleWidth_whenPixelAspectRatioIsSquare() {
        val eventListener =
            TextureExoPlayerEventListener(mockExoPlayer!!, mockCallbacks!!, true)
        val size = VideoSize(800, 400, 1f)
        Mockito.`when`<VideoSize?>(mockExoPlayer.getVideoSize()).thenReturn(size)
        Mockito.`when`<Long?>(mockExoPlayer.getDuration()).thenReturn(10L)

        eventListener.onPlaybackStateChanged(Player.STATE_READY)
        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks).onInitialized(800, 400, 10L, 0)
    }

    @Test
    fun onPlaybackStateChangedReadyScalesWidthByPixelAspectRatio_whenAnamorphicAndRotationCorrected() {
        val eventListener =
            TextureExoPlayerEventListener(mockExoPlayer!!, mockCallbacks!!, false)
        // ExoPlayer reports a pixel aspect ratio that already accounts for the applied rotation,
        // so the width is scaled the same way regardless of the rotation correction.
        val size = VideoSize(1080, 720, 0.375f)
        val rotationCorrection = 90
        val videoFormat = Format.Builder().setRotationDegrees(rotationCorrection).build()

        Mockito.`when`<VideoSize?>(mockExoPlayer.getVideoSize()).thenReturn(size)
        Mockito.`when`<Long?>(mockExoPlayer.getDuration()).thenReturn(10L)
        Mockito.`when`<Format?>(mockExoPlayer.getVideoFormat()).thenReturn(videoFormat)

        eventListener.onPlaybackStateChanged(Player.STATE_READY)
        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks)
            .onInitialized(405, 720, 10L, rotationCorrection)
    }

    @Test
    fun onPlaybackStateChangedReadyReportsAtLeastOnePixel_whenPixelAspectRatioIsDegenerate() {
        val eventListener =
            TextureExoPlayerEventListener(mockExoPlayer!!, mockCallbacks!!, true)
        // A malformed ratio would otherwise round the width down to zero.
        val size = VideoSize(800, 400, 0.0001f)
        Mockito.`when`<VideoSize?>(mockExoPlayer.getVideoSize()).thenReturn(size)
        Mockito.`when`<Long?>(mockExoPlayer.getDuration()).thenReturn(10L)

        eventListener.onPlaybackStateChanged(Player.STATE_READY)
        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks).onInitialized(1, 400, 10L, 0)
    }
}
