// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import androidx.media3.common.Format
import androidx.media3.common.Player
import androidx.media3.exoplayer.ExoPlayer
import io.flutter.plugins.videoplayer.platformview.PlatformViewExoPlayerEventListener
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.Mock
import org.mockito.Mockito
import org.mockito.junit.MockitoJUnit
import org.mockito.junit.MockitoRule
import org.robolectric.RobolectricTestRunner

/**
 * Unit tests for [PlatformViewExoPlayerEventListener].
 * 
 * 
 * This test suite *narrowly verifies* that the events emitted by the underlying [ ] instance are translated to the callback interface we expect
 * ([VideoPlayerCallbacks] and/or interface with the player instance as expected).
 */
@RunWith(RobolectricTestRunner::class)
class PlatformViewExoPlayerEventListenerTest {
    @Mock
    private val mockExoPlayer: ExoPlayer? = null

    @Mock
    private val mockCallbacks: VideoPlayerCallbacks? = null
    private var eventListener: ExoPlayerEventListener? = null

    @Rule
    var initRule: MockitoRule = MockitoJUnit.rule()

    @Before
    fun setUp() {
        eventListener = PlatformViewExoPlayerEventListener(mockExoPlayer!!, mockCallbacks!!)
    }

    @Test
    fun onPlaybackStateChangedReadySendInitialized() {
        eventListener = PlatformViewExoPlayerEventListener(mockExoPlayer!!, mockCallbacks!!)

        val format = Format.Builder().setWidth(800).setHeight(400).build()
        Mockito.`when`<Format?>(mockExoPlayer.getVideoFormat()).thenReturn(format)
        Mockito.`when`<Long?>(mockExoPlayer.getDuration()).thenReturn(10L)

        eventListener!!.onPlaybackStateChanged(Player.STATE_READY)
        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks).onInitialized(800, 400, 10L, 0)
    }

    @Test
    fun onPlaybackStateChangedReadyInPortraitMode90DegreesSwapsWidthAndHeight() {
        eventListener = PlatformViewExoPlayerEventListener(mockExoPlayer!!, mockCallbacks!!)

        val format =
            Format.Builder().setWidth(800).setHeight(400).setRotationDegrees(90).build()
        Mockito.`when`<Format?>(mockExoPlayer.getVideoFormat()).thenReturn(format)
        Mockito.`when`<Long?>(mockExoPlayer.getDuration()).thenReturn(10L)

        eventListener!!.onPlaybackStateChanged(Player.STATE_READY)
        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks).onInitialized(400, 800, 10L, 0)
    }

    @Test
    fun onPlaybackStateChangedReadyInPortraitMode270DegreesSwapsWidthAndHeight() {
        eventListener = PlatformViewExoPlayerEventListener(mockExoPlayer!!, mockCallbacks!!)

        val format =
            Format.Builder().setWidth(800).setHeight(400).setRotationDegrees(270).build()
        Mockito.`when`<Format?>(mockExoPlayer.getVideoFormat()).thenReturn(format)
        Mockito.`when`<Long?>(mockExoPlayer.getDuration()).thenReturn(10L)

        eventListener!!.onPlaybackStateChanged(Player.STATE_READY)
        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks).onInitialized(400, 800, 10L, 0)
    }

    @Test
    fun onPlaybackStateChangedReadyScalesWidthByPixelAspectRatio_whenContentIsAnamorphic() {
        eventListener = PlatformViewExoPlayerEventListener(mockExoPlayer!!, mockCallbacks!!)

        // Anamorphic content: 1080x720 coded pixels with a 3:8 pixel aspect ratio displays as 405x720.
        val format =
            Format.Builder().setWidth(1080).setHeight(720).setPixelWidthHeightRatio(0.375f).build()
        Mockito.`when`<Format?>(mockExoPlayer.getVideoFormat()).thenReturn(format)
        Mockito.`when`<Long?>(mockExoPlayer.getDuration()).thenReturn(10L)

        eventListener!!.onPlaybackStateChanged(Player.STATE_READY)
        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks).onInitialized(405, 720, 10L, 0)
    }

    @Test
    fun onPlaybackStateChangedReadyScalesThenSwaps_whenAnamorphicAndRotated90Degrees() {
        eventListener = PlatformViewExoPlayerEventListener(mockExoPlayer!!, mockCallbacks!!)

        // The display size of the unrotated frame is 405x720, so rotating it yields 720x405.
        val format =
            Format.Builder()
                .setWidth(1080)
                .setHeight(720)
                .setPixelWidthHeightRatio(0.375f)
                .setRotationDegrees(90)
                .build()
        Mockito.`when`<Format?>(mockExoPlayer.getVideoFormat()).thenReturn(format)
        Mockito.`when`<Long?>(mockExoPlayer.getDuration()).thenReturn(10L)

        eventListener!!.onPlaybackStateChanged(Player.STATE_READY)
        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks).onInitialized(720, 405, 10L, 0)
    }

    @Test
    fun onPlaybackStateChangedReadyReportsAtLeastOnePixel_whenPixelAspectRatioIsDegenerate() {
        eventListener = PlatformViewExoPlayerEventListener(mockExoPlayer!!, mockCallbacks!!)

        // A malformed ratio would otherwise round the width down to zero.
        val format =
            Format.Builder().setWidth(800).setHeight(400).setPixelWidthHeightRatio(0.0001f).build()
        Mockito.`when`<Format?>(mockExoPlayer.getVideoFormat()).thenReturn(format)
        Mockito.`when`<Long?>(mockExoPlayer.getDuration()).thenReturn(10L)

        eventListener!!.onPlaybackStateChanged(Player.STATE_READY)
        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks).onInitialized(1, 400, 10L, 0)
    }

    @Test
    fun onPlaybackStateChangedReadyLeavesUnknownWidthUnscaled() {
        eventListener = PlatformViewExoPlayerEventListener(mockExoPlayer!!, mockCallbacks!!)

        // Format.NO_VALUE must not be turned into a bogus scaled width.
        val format = Format.Builder().setHeight(400).setPixelWidthHeightRatio(0.375f).build()
        Mockito.`when`<Format?>(mockExoPlayer.getVideoFormat()).thenReturn(format)
        Mockito.`when`<Long?>(mockExoPlayer.getDuration()).thenReturn(10L)

        eventListener!!.onPlaybackStateChanged(Player.STATE_READY)
        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks)
            .onInitialized(Format.NO_VALUE, 400, 10L, 0)
    }
}
