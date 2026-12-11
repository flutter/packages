// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import android.content.Context
import android.view.Surface
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.PlaybackParameters
import androidx.media3.common.Player
import androidx.media3.common.VideoSize
import androidx.media3.exoplayer.ExoPlayer
import io.flutter.plugins.videoplayer.texture.TextureVideoPlayer
import io.flutter.view.TextureRegistry.SurfaceProducer
import org.junit.Assert
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.junit.MockitoJUnit
import org.mockito.junit.MockitoRule
import org.mockito.kotlin.any
import org.mockito.kotlin.argumentCaptor
import org.mockito.kotlin.eq
import org.mockito.kotlin.inOrder
import org.mockito.kotlin.mock
import org.mockito.kotlin.mockConstruction
import org.mockito.kotlin.never
import org.mockito.kotlin.reset
import org.mockito.kotlin.verify
import org.mockito.kotlin.verifyNoMoreInteractions
import org.mockito.kotlin.whenever
import org.robolectric.RobolectricTestRunner

/**
 * Unit tests for [TextureVideoPlayer].
 *
 * This test suite *narrowly verifies* that [TextureVideoPlayer] interfaces with the [ExoPlayer]
 * interface *exactly* as it did when the test suite was created. That is, if the behavior changes,
 * this test will need to change. However, this suite should catch bugs related to *"this is a safe
 * refactor with no behavior changes"*.
 */
@RunWith(RobolectricTestRunner::class)
class TextureVideoPlayerTest {
  private lateinit var fakeVideoAsset: FakeVideoAsset

  private val mockEvents: VideoPlayerCallbacks = mock()

  private val mockProducer: SurfaceProducer = mock()

  private val mockExoPlayer: ExoPlayer = mock()

  @get:Rule var initRule: MockitoRule = MockitoJUnit.rule()

  @Before
  fun setUp() {
    fakeVideoAsset = FakeVideoAsset(FAKE_ASSET_URL)
    whenever(mockProducer.getSurface()).thenReturn(mock<Surface>())
    whenever(mockProducer.handlesCropAndRotation()).thenReturn(true)
  }

  private fun createVideoPlayer(): VideoPlayer {
    return createVideoPlayer(VideoPlayerOptions())
  }

  private fun createVideoPlayer(options: VideoPlayerOptions): TextureVideoPlayer {
    return TextureVideoPlayer(mockEvents, mockProducer, fakeVideoAsset.mediaItem, options) {
      mockExoPlayer
    }
  }

  @Test
  fun loadsAndPreparesProvidedMediaEnablesAudioFocusByDefault() {
    val videoPlayer = createVideoPlayer()

    verify(mockExoPlayer).setMediaItem(fakeVideoAsset.mediaItem)
    verify(mockExoPlayer).prepare()
    verify(mockProducer).getSurface()
    verify(mockExoPlayer).setVideoSurface(any())

    val attributesCaptor = argumentCaptor<AudioAttributes>()
    verify(mockExoPlayer).setAudioAttributes(attributesCaptor.capture(), eq(true))
    Assert.assertEquals(
        C.AUDIO_CONTENT_TYPE_MOVIE.toLong(), attributesCaptor.firstValue.contentType.toLong())

    videoPlayer.dispose()
  }

  @Test
  fun onSurfaceProducerCleanupAndAvailableRemovesAndRestoresSurface() {
    val videoPlayer = createVideoPlayer()

    val callbackCaptor = argumentCaptor<SurfaceProducer.Callback>()
    verify(mockProducer).setCallback(callbackCaptor.capture())
    verify(mockExoPlayer).setVideoSurface(any())
    verify(mockExoPlayer, never()).release()

    whenever(mockExoPlayer.getCurrentPosition()).thenReturn(10L)
    whenever(mockExoPlayer.getRepeatMode()).thenReturn(Player.REPEAT_MODE_ALL)
    whenever(mockExoPlayer.getVolume()).thenReturn(0.5f)
    whenever(mockExoPlayer.getPlaybackParameters()).thenReturn(PlaybackParameters(2.5f))

    val producerLifecycle = callbackCaptor.firstValue
    producerLifecycle.onSurfaceCleanup()

    verify(mockExoPlayer).setVideoSurface(null)

    reset(mockExoPlayer)
    producerLifecycle.onSurfaceAvailable()

    verify(mockExoPlayer).setVideoSurface(any())

    videoPlayer.dispose()
  }

  @Test
  fun onSurfaceProducerCleanupDoesNotStopOrPauseVideo() {
    val videoPlayer = createVideoPlayer()

    val callbackCaptor = argumentCaptor<SurfaceProducer.Callback>()
    verify(mockProducer).setCallback(callbackCaptor.capture())
    val producerLifecycle = callbackCaptor.firstValue
    producerLifecycle.onSurfaceCleanup()

    verify(mockExoPlayer, never()).stop()
    verify(mockExoPlayer, never()).pause()
    verify(mockExoPlayer, never()).setPlayWhenReady(any())

    videoPlayer.dispose()
  }

  @Test
  fun onInitializedCalledWhenVideoPlayerInitiallyCreated() {
    val videoPlayer = createVideoPlayer()

    // Pretend we have a video, and capture the registered event listener.
    whenever(mockExoPlayer.getVideoSize()).thenReturn(VideoSize(300, 200))
    val listenerCaptor = argumentCaptor<Player.Listener>()
    verify(mockExoPlayer).addListener(listenerCaptor.capture())
    val listener = listenerCaptor.firstValue

    // Trigger an event that would trigger onInitialized.
    listener.onPlaybackStateChanged(Player.STATE_READY)
    verify(mockEvents).onInitialized(any(), any(), any(), any())

    videoPlayer.dispose()
  }

  @Test
  fun onSurfaceAvailableDoesNotSendInitializeEventAgain() {
    // The VideoPlayer contract assumes that the event "initialized" is sent exactly once
    // (duplicate events cause an error to be thrown at the shared Dart layer). This test verifies
    // that the onInitialized event is sent exactly once per player.
    //
    // Regression test for https://github.com/flutter/flutter/issues/154602.
    val videoPlayer = createVideoPlayer()
    whenever(mockExoPlayer.getVideoSize()).thenReturn(VideoSize(300, 200))

    // Capture the lifecycle events so we can simulate onSurfaceAvailable/Cleanup.
    val callbackCaptor = argumentCaptor<SurfaceProducer.Callback>()
    verify(mockProducer).setCallback(callbackCaptor.capture())
    val producerLifecycle = callbackCaptor.firstValue

    val listenerCaptor = argumentCaptor<Player.Listener>()
    verify(mockExoPlayer).addListener(listenerCaptor.capture())
    val listener = listenerCaptor.firstValue

    // Trigger ready state, which should trigger initialization.
    listener.onPlaybackStateChanged(Player.STATE_READY)
    verify(mockEvents).onInitialized(any(), any(), any(), any())

    // Trigger cleanup/available.
    producerLifecycle.onSurfaceCleanup()
    producerLifecycle.onSurfaceAvailable()

    // It should still only have been called the one time.
    verify(mockEvents).onInitialized(any(), any(), any(), any())

    videoPlayer.dispose()
  }

  @Test
  fun onSurfaceAvailableWithoutCleanupDoesNotRecreate() {
    // Initially create the video player, which creates the initial surface.
    val videoPlayer = createVideoPlayer()
    verify(mockProducer).getSurface()
    verify(mockProducer).handlesCropAndRotation()

    // Capture the lifecycle events so we can simulate onSurfaceAvailable/Cleanup.
    val callbackCaptor = argumentCaptor<SurfaceProducer.Callback>()
    verify(mockProducer).setCallback(callbackCaptor.capture())
    val producerLifecycle = callbackCaptor.firstValue

    // Calling onSurfaceAvailable does not do anything, since the surface was never cleaned up.
    producerLifecycle.onSurfaceAvailable()
    verifyNoMoreInteractions(mockProducer)

    videoPlayer.dispose()
  }

  @Test
  fun disposeReleasesExoPlayerBeforeTexture() {
    val videoPlayer = createVideoPlayer()

    videoPlayer.dispose()

    // Regression test for https://github.com/flutter/flutter/issues/156158.
    // The player must be destroyed before the surface it is writing to.
    val inOrderVerification = inOrder(mockExoPlayer, mockProducer)
    inOrderVerification.verify(mockExoPlayer).release()
    inOrderVerification.verify(mockProducer).release()
  }

  @Test
  fun create_withBackBufferDuration_setsLoadControl() {
    val mockContext = mock<Context>()
    val options = VideoPlayerOptions()
    options.backBufferDurationMs = 20000L

    mockConstruction<ExoPlayer.Builder> { mock, _ ->
          whenever(mock!!.setLoadControl(any())).thenReturn(mock)
          whenever(mock.setTrackSelector(any())).thenReturn(mock)
          whenever(mock.setMediaSourceFactory(any())).thenReturn(mock)
          whenever(mock.build()).thenReturn(mockExoPlayer)
        }
        .use { mockedBuilder ->
          val player =
              TextureVideoPlayer.Companion.create(
                  mockContext, mockEvents, mockProducer, fakeVideoAsset, options)
          Assert.assertEquals(1, mockedBuilder.constructed().size.toLong())
          val builderMock = mockedBuilder.constructed().get(0)
          verify(builderMock).setLoadControl(any())
          player.dispose()
        }
  }

  companion object {
    private const val FAKE_ASSET_URL = "https://flutter.dev/movie.mp4"
  }
}
