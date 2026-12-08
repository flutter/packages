// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import android.os.Looper
import androidx.media3.common.C
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.Timeline
import androidx.media3.exoplayer.ExoPlayer
import org.junit.Assert
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.Mock
import org.mockito.Mockito
import org.mockito.junit.MockitoJUnit
import org.mockito.junit.MockitoRule
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows
import java.time.Duration

/**
 * Unit tests for [ExoPlayerEventListener].
 * 
 * 
 * This test suite *narrowly verifies* that the events emitted by the underlying [ ] instance are translated to the callback interface we expect
 * ([VideoPlayerCallbacks] and/or interface with the player instance as expected).
 */
@RunWith(RobolectricTestRunner::class)
class ExoPlayerEventListenerTest {
    @Mock
    private val mockExoPlayer: ExoPlayer? = null

    @Mock
    private val mockCallbacks: VideoPlayerCallbacks? = null
    private var eventListener: TestExoPlayerEventListener? = null

    @Rule
    var initRule: MockitoRule = MockitoJUnit.rule()

    /**
     * A test subclass of [ExoPlayerEventListener] that exposes the abstract class for testing.
     */
    private class TestExoPlayerEventListener(
        exoPlayer: ExoPlayer,
        callbacks: VideoPlayerCallbacks
    ) : ExoPlayerEventListener(exoPlayer, callbacks) {
        private var calledSendInitialized = false

        override fun sendInitialized() {
            calledSendInitialized = true
        }

        fun calledSendInitialized(): Boolean {
            return calledSendInitialized
        }
    }

    @Before
    fun setUp() {
        eventListener = TestExoPlayerEventListener(mockExoPlayer!!, mockCallbacks!!)
    }

    @Test
    fun onPlaybackStateChangedBufferingSendsBuffering() {
        eventListener!!.onPlaybackStateChanged(Player.STATE_BUFFERING)

        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks)
            .onPlaybackStateChanged(PlatformPlaybackState.BUFFERING)
        Mockito.verifyNoMoreInteractions(mockCallbacks)
    }

    @Test
    fun onPlaybackStateChangedEndedSendsEnded() {
        eventListener!!.onPlaybackStateChanged(Player.STATE_ENDED)

        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks)
            .onPlaybackStateChanged(PlatformPlaybackState.ENDED)
        Mockito.verifyNoMoreInteractions(mockCallbacks)
    }

    @Test
    fun onPlaybackStateChangedIdleSendsIdle() {
        eventListener!!.onPlaybackStateChanged(Player.STATE_IDLE)

        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks)
            .onPlaybackStateChanged(PlatformPlaybackState.IDLE)
        Mockito.verifyNoMoreInteractions(mockCallbacks)
    }

    @Test
    fun onPlaybackStateChangedReadySendsInitializedAndReady() {
        Mockito.`when`<Long?>(mockExoPlayer!!.getDuration()).thenReturn(10L)

        eventListener!!.onPlaybackStateChanged(Player.STATE_READY)

        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks)
            .onPlaybackStateChanged(PlatformPlaybackState.READY)
        Mockito.verifyNoMoreInteractions(mockCallbacks)
        Assert.assertTrue(eventListener!!.calledSendInitialized())
    }

    @Test
    fun onPlaybackStateChangedReadyDelaysInitializationWhenDurationUnsetForNonLiveMedia() {
        Mockito.`when`<Long?>(mockExoPlayer!!.getDuration()).thenReturn(C.TIME_UNSET)
        Mockito.`when`<Boolean?>(mockExoPlayer.isCurrentMediaItemLive()).thenReturn(false)
        Mockito.`when`<Boolean?>(mockExoPlayer.isCurrentMediaItemDynamic()).thenReturn(false)

        eventListener!!.onPlaybackStateChanged(Player.STATE_READY)

        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks)
            .onPlaybackStateChanged(PlatformPlaybackState.READY)
        Mockito.verifyNoMoreInteractions(mockCallbacks)
        Assert.assertFalse(eventListener!!.calledSendInitialized())
    }

    @Test
    fun onPlaybackStateChangedReadySendsInitializedImmediatelyWhenDurationAvailable() {
        Mockito.`when`<Long?>(mockExoPlayer!!.getDuration()).thenReturn(10L)

        eventListener!!.onPlaybackStateChanged(Player.STATE_READY)

        Assert.assertTrue(eventListener!!.calledSendInitialized())
    }

    @Test
    fun onPlaybackStateChangedReadyFallsBackWhenDurationRemainsUnset() {
        Mockito.`when`<Long?>(mockExoPlayer!!.getDuration()).thenReturn(C.TIME_UNSET)
        Mockito.`when`<Boolean?>(mockExoPlayer.isCurrentMediaItemLive()).thenReturn(false)
        Mockito.`when`<Boolean?>(mockExoPlayer.isCurrentMediaItemDynamic()).thenReturn(false)

        eventListener!!.onPlaybackStateChanged(Player.STATE_READY)
        Assert.assertFalse(eventListener!!.calledSendInitialized())

        Shadows.shadowOf(Looper.getMainLooper())
            .idleFor(
                Duration.ofMillis(ExoPlayerEventListener.DURATION_UNSET_INITIALIZATION_TIMEOUT_MS)
            )

        Assert.assertTrue(eventListener!!.calledSendInitialized())
    }

    @Test
    fun onTimelineChangedSendsInitializedWhenDurationBecomesAvailable() {
        Mockito.`when`<Long?>(mockExoPlayer!!.getDuration()).thenReturn(C.TIME_UNSET)
        Mockito.`when`<Boolean?>(mockExoPlayer.isCurrentMediaItemLive()).thenReturn(false)
        Mockito.`when`<Boolean?>(mockExoPlayer.isCurrentMediaItemDynamic()).thenReturn(false)

        eventListener!!.onPlaybackStateChanged(Player.STATE_READY)
        Assert.assertFalse(eventListener!!.calledSendInitialized())

        Mockito.`when`<Int?>(mockExoPlayer.getPlaybackState()).thenReturn(Player.STATE_READY)
        Mockito.`when`<Long?>(mockExoPlayer.getDuration()).thenReturn(10L)

        eventListener!!.onTimelineChanged(
            Mockito.mock<Timeline?>(Timeline::class.java),
            Player.TIMELINE_CHANGE_REASON_SOURCE_UPDATE
        )

        Assert.assertTrue(eventListener!!.calledSendInitialized())
    }

    @Test
    fun onErrorBehindLiveWindowSeekToDefaultAndPrepare() {
        eventListener!!.onPlayerError(
            PlaybackException("SORT_OF_OK", null, PlaybackException.ERROR_CODE_BEHIND_LIVE_WINDOW)
        )

        Mockito.verify<ExoPlayer?>(mockExoPlayer).seekToDefaultPosition()
        Mockito.verify<ExoPlayer?>(mockExoPlayer).prepare()
        Mockito.verifyNoInteractions(mockCallbacks)
    }

    @Test
    fun onIsPlayingChangedToggled() {
        eventListener!!.onIsPlayingChanged(true)
        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks).onIsPlayingStateUpdate(true)

        eventListener!!.onIsPlayingChanged(false)
        Mockito.verify<VideoPlayerCallbacks?>(mockCallbacks).onIsPlayingStateUpdate(false)
    }
}
