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
import java.time.Duration
import org.junit.Assert
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.junit.MockitoJUnit
import org.mockito.junit.MockitoRule
import org.mockito.kotlin.mock
import org.mockito.kotlin.verify
import org.mockito.kotlin.verifyNoInteractions
import org.mockito.kotlin.verifyNoMoreInteractions
import org.mockito.kotlin.whenever
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows

/**
 * Unit tests for [ExoPlayerEventListener].
 *
 * This test suite *narrowly verifies* that the events emitted by the underlying [ ] instance are
 * translated to the callback interface we expect ([VideoPlayerCallbacks] and/or interface with the
 * player instance as expected).
 */
@RunWith(RobolectricTestRunner::class)
class ExoPlayerEventListenerTest {
  private val mockExoPlayer: ExoPlayer = mock()

  private val mockCallbacks: VideoPlayerCallbacks = mock()
  private var eventListener: TestExoPlayerEventListener? = null

  @get:Rule var initRule: MockitoRule = MockitoJUnit.rule()

  /** A test subclass of [ExoPlayerEventListener] that exposes the abstract class for testing. */
  private class TestExoPlayerEventListener(exoPlayer: ExoPlayer, callbacks: VideoPlayerCallbacks) :
      ExoPlayerEventListener(exoPlayer, callbacks) {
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
    eventListener = TestExoPlayerEventListener(mockExoPlayer, mockCallbacks)
  }

  @Test
  fun onPlaybackStateChangedBufferingSendsBuffering() {
    eventListener!!.onPlaybackStateChanged(Player.STATE_BUFFERING)

    verify(mockCallbacks).onPlaybackStateChanged(PlatformPlaybackState.BUFFERING)
    verifyNoMoreInteractions(mockCallbacks)
  }

  @Test
  fun onPlaybackStateChangedEndedSendsEnded() {
    eventListener!!.onPlaybackStateChanged(Player.STATE_ENDED)

    verify(mockCallbacks).onPlaybackStateChanged(PlatformPlaybackState.ENDED)
    verifyNoMoreInteractions(mockCallbacks)
  }

  @Test
  fun onPlaybackStateChangedIdleSendsIdle() {
    eventListener!!.onPlaybackStateChanged(Player.STATE_IDLE)

    verify(mockCallbacks).onPlaybackStateChanged(PlatformPlaybackState.IDLE)
    verifyNoMoreInteractions(mockCallbacks)
  }

  @Test
  fun onPlaybackStateChangedReadySendsInitializedAndReady() {
    whenever(mockExoPlayer.getDuration()).thenReturn(10L)

    eventListener!!.onPlaybackStateChanged(Player.STATE_READY)

    verify(mockCallbacks).onPlaybackStateChanged(PlatformPlaybackState.READY)
    verifyNoMoreInteractions(mockCallbacks)
    Assert.assertTrue(eventListener!!.calledSendInitialized())
  }

  @Test
  fun onPlaybackStateChangedReadyDelaysInitializationWhenDurationUnsetForNonLiveMedia() {
    whenever(mockExoPlayer.getDuration()).thenReturn(C.TIME_UNSET)
    whenever(mockExoPlayer.isCurrentMediaItemLive()).thenReturn(false)
    whenever(mockExoPlayer.isCurrentMediaItemDynamic()).thenReturn(false)

    eventListener!!.onPlaybackStateChanged(Player.STATE_READY)

    verify(mockCallbacks).onPlaybackStateChanged(PlatformPlaybackState.READY)
    verifyNoMoreInteractions(mockCallbacks)
    Assert.assertFalse(eventListener!!.calledSendInitialized())
  }

  @Test
  fun onPlaybackStateChangedReadySendsInitializedImmediatelyWhenDurationAvailable() {
    whenever(mockExoPlayer.getDuration()).thenReturn(10L)

    eventListener!!.onPlaybackStateChanged(Player.STATE_READY)

    Assert.assertTrue(eventListener!!.calledSendInitialized())
  }

  @Test
  fun onPlaybackStateChangedReadyFallsBackWhenDurationRemainsUnset() {
    whenever(mockExoPlayer.getDuration()).thenReturn(C.TIME_UNSET)
    whenever(mockExoPlayer.isCurrentMediaItemLive()).thenReturn(false)
    whenever(mockExoPlayer.isCurrentMediaItemDynamic()).thenReturn(false)

    eventListener!!.onPlaybackStateChanged(Player.STATE_READY)
    Assert.assertFalse(eventListener!!.calledSendInitialized())

    Shadows.shadowOf(Looper.getMainLooper())
        .idleFor(Duration.ofMillis(ExoPlayerEventListener.DURATION_UNSET_INITIALIZATION_TIMEOUT_MS))

    Assert.assertTrue(eventListener!!.calledSendInitialized())
  }

  @Test
  fun onTimelineChangedSendsInitializedWhenDurationBecomesAvailable() {
    whenever(mockExoPlayer.getDuration()).thenReturn(C.TIME_UNSET)
    whenever(mockExoPlayer.isCurrentMediaItemLive()).thenReturn(false)
    whenever(mockExoPlayer.isCurrentMediaItemDynamic()).thenReturn(false)

    eventListener!!.onPlaybackStateChanged(Player.STATE_READY)
    Assert.assertFalse(eventListener!!.calledSendInitialized())

    whenever(mockExoPlayer.getPlaybackState()).thenReturn(Player.STATE_READY)
    whenever(mockExoPlayer.getDuration()).thenReturn(10L)

    eventListener!!.onTimelineChanged(mock<Timeline>(), Player.TIMELINE_CHANGE_REASON_SOURCE_UPDATE)

    Assert.assertTrue(eventListener!!.calledSendInitialized())
  }

  @Test
  fun onErrorBehindLiveWindowSeekToDefaultAndPrepare() {
    eventListener!!.onPlayerError(
        PlaybackException("SORT_OF_OK", null, PlaybackException.ERROR_CODE_BEHIND_LIVE_WINDOW))

    verify(mockExoPlayer).seekToDefaultPosition()
    verify(mockExoPlayer).prepare()
    verifyNoInteractions(mockCallbacks)
  }

  @Test
  fun onIsPlayingChangedToggled() {
    eventListener!!.onIsPlayingChanged(true)
    verify(mockCallbacks).onIsPlayingStateUpdate(true)

    eventListener!!.onIsPlayingChanged(false)
    verify(mockCallbacks).onIsPlayingStateUpdate(false)
  }
}
