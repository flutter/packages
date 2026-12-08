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
import androidx.media3.exoplayer.LoadControl
import androidx.media3.exoplayer.source.MediaSource
import androidx.media3.exoplayer.trackselection.TrackSelector
import io.flutter.plugins.videoplayer.texture.TextureVideoPlayer
import io.flutter.view.TextureRegistry.SurfaceProducer
import org.junit.Assert
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.ArgumentCaptor
import org.mockito.ArgumentMatchers
import org.mockito.Captor
import org.mockito.Mock
import org.mockito.MockedConstruction
import org.mockito.Mockito
import org.mockito.junit.MockitoJUnit
import org.mockito.junit.MockitoRule
import org.robolectric.RobolectricTestRunner

/**
 * Unit tests for [TextureVideoPlayer].
 * 
 * 
 * This test suite *narrowly verifies* that [TextureVideoPlayer] interfaces with the
 * [ExoPlayer] interface *exactly* as it did when the test suite was created. That is,
 * if the behavior changes, this test will need to change. However, this suite should catch bugs
 * related to *"this is a safe refactor with no behavior changes"*.
 */
@RunWith(RobolectricTestRunner::class)
class TextureVideoPlayerTest {
    private var fakeVideoAsset: FakeVideoAsset? = null

    @Mock
    private val mockEvents: VideoPlayerCallbacks? = null

    @Mock
    private val mockProducer: SurfaceProducer? = null

    @Mock
    private val mockExoPlayer: ExoPlayer? = null

    @Captor
    private val attributesCaptor: ArgumentCaptor<AudioAttributes?>? = null

    @Captor
    private val callbackCaptor: ArgumentCaptor<SurfaceProducer.Callback>? = null

    @Captor
    private val listenerCaptor: ArgumentCaptor<Player.Listener>? = null

    @Rule
    var initRule: MockitoRule = MockitoJUnit.rule()

    @Before
    fun setUp() {
        fakeVideoAsset = FakeVideoAsset(FAKE_ASSET_URL)
        Mockito.`when`<Surface?>(mockProducer!!.getSurface()).thenReturn(
            Mockito.mock<Surface?>(
                Surface::class.java
            )
        )
        Mockito.`when`<Boolean?>(mockProducer.handlesCropAndRotation()).thenReturn(true)
    }

    private fun createVideoPlayer(): VideoPlayer {
        return createVideoPlayer(VideoPlayerOptions())
    }

    private fun createVideoPlayer(options: VideoPlayerOptions): TextureVideoPlayer {
        return TextureVideoPlayer(
            mockEvents!!, mockProducer!!, fakeVideoAsset!!.mediaItem, options
        ) { mockExoPlayer!! }
    }

    @Test
    fun loadsAndPreparesProvidedMediaEnablesAudioFocusByDefault() {
        val videoPlayer = createVideoPlayer()

        Mockito.verify<ExoPlayer?>(mockExoPlayer).setMediaItem(fakeVideoAsset!!.mediaItem)
        Mockito.verify<ExoPlayer?>(mockExoPlayer).prepare()
        Mockito.verify<SurfaceProducer?>(mockProducer).getSurface()
        Mockito.verify<ExoPlayer?>(mockExoPlayer).setVideoSurface(ArgumentMatchers.any<Surface?>())

        Mockito.verify<ExoPlayer?>(mockExoPlayer)
            .setAudioAttributes(attributesCaptor!!.capture()!!, ArgumentMatchers.eq(true))
        Assert.assertEquals(
            C.AUDIO_CONTENT_TYPE_MOVIE.toLong(),
            attributesCaptor.getValue()!!.contentType.toLong()
        )

        videoPlayer.dispose()
    }

    @Test
    fun onSurfaceProducerCleanupAndAvailableRemovesAndRestoresSurface() {
        val videoPlayer = createVideoPlayer()

        Mockito.verify<SurfaceProducer?>(mockProducer).setCallback(callbackCaptor!!.capture())
        Mockito.verify<ExoPlayer?>(mockExoPlayer)
            .setVideoSurface(ArgumentMatchers.notNull<Surface?>())
        Mockito.verify<ExoPlayer?>(mockExoPlayer, Mockito.never()).release()

        Mockito.`when`<Long?>(mockExoPlayer!!.getCurrentPosition()).thenReturn(10L)
        Mockito.`when`<Int?>(mockExoPlayer.getRepeatMode()).thenReturn(Player.REPEAT_MODE_ALL)
        Mockito.`when`<Float?>(mockExoPlayer.getVolume()).thenReturn(0.5f)
        Mockito.`when`<PlaybackParameters?>(mockExoPlayer.getPlaybackParameters())
            .thenReturn(PlaybackParameters(2.5f))

        val producerLifecycle = callbackCaptor.getValue()
        producerLifecycle.onSurfaceCleanup()

        Mockito.verify<ExoPlayer?>(mockExoPlayer).setVideoSurface(null)

        Mockito.reset<ExoPlayer?>(mockExoPlayer)
        producerLifecycle.onSurfaceAvailable()

        Mockito.verify<ExoPlayer?>(mockExoPlayer)
            .setVideoSurface(ArgumentMatchers.notNull<Surface?>())

        videoPlayer.dispose()
    }

    @Test
    fun onSurfaceProducerCleanupDoesNotStopOrPauseVideo() {
        val videoPlayer = createVideoPlayer()

        Mockito.verify<SurfaceProducer?>(mockProducer).setCallback(callbackCaptor!!.capture())
        val producerLifecycle = callbackCaptor.getValue()
        producerLifecycle.onSurfaceCleanup()

        Mockito.verify<ExoPlayer?>(mockExoPlayer, Mockito.never()).stop()
        Mockito.verify<ExoPlayer?>(mockExoPlayer, Mockito.never()).pause()
        Mockito.verify<ExoPlayer?>(mockExoPlayer, Mockito.never())
            .setPlayWhenReady(ArgumentMatchers.anyBoolean())

        videoPlayer.dispose()
    }

    @Test
    fun onInitializedCalledWhenVideoPlayerInitiallyCreated() {
        val videoPlayer = createVideoPlayer()

        // Pretend we have a video, and capture the registered event listener.
        Mockito.`when`<VideoSize?>(mockExoPlayer!!.getVideoSize()).thenReturn(VideoSize(300, 200))
        Mockito.verify<ExoPlayer?>(mockExoPlayer).addListener(listenerCaptor!!.capture())
        val listener = listenerCaptor.getValue()

        // Trigger an event that would trigger onInitialized.
        listener.onPlaybackStateChanged(Player.STATE_READY)
        Mockito.verify<VideoPlayerCallbacks?>(mockEvents).onInitialized(
            ArgumentMatchers.anyInt(),
            ArgumentMatchers.anyInt(),
            ArgumentMatchers.anyLong(),
            ArgumentMatchers.anyInt()
        )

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
        Mockito.`when`<VideoSize?>(mockExoPlayer!!.getVideoSize()).thenReturn(VideoSize(300, 200))

        // Capture the lifecycle events so we can simulate onSurfaceAvailable/Cleanup.
        Mockito.verify<SurfaceProducer?>(mockProducer).setCallback(callbackCaptor!!.capture())
        val producerLifecycle = callbackCaptor.getValue()

        Mockito.verify<ExoPlayer?>(mockExoPlayer).addListener(listenerCaptor!!.capture())
        val listener = listenerCaptor.getValue()

        // Trigger ready state, which should trigger initialization.
        listener.onPlaybackStateChanged(Player.STATE_READY)
        Mockito.verify<VideoPlayerCallbacks?>(mockEvents).onInitialized(
            ArgumentMatchers.anyInt(),
            ArgumentMatchers.anyInt(),
            ArgumentMatchers.anyLong(),
            ArgumentMatchers.anyInt()
        )

        // Trigger cleanup/available.
        producerLifecycle.onSurfaceCleanup()
        producerLifecycle.onSurfaceAvailable()

        // It should still only have been called the one time.
        Mockito.verify<VideoPlayerCallbacks?>(mockEvents).onInitialized(
            ArgumentMatchers.anyInt(),
            ArgumentMatchers.anyInt(),
            ArgumentMatchers.anyLong(),
            ArgumentMatchers.anyInt()
        )

        videoPlayer.dispose()
    }

    @Test
    fun onSurfaceAvailableWithoutCleanupDoesNotRecreate() {
        // Initially create the video player, which creates the initial surface.
        val videoPlayer = createVideoPlayer()
        Mockito.verify<SurfaceProducer?>(mockProducer).getSurface()
        Mockito.verify<SurfaceProducer?>(mockProducer).handlesCropAndRotation()

        // Capture the lifecycle events so we can simulate onSurfaceAvailable/Cleanup.
        Mockito.verify<SurfaceProducer?>(mockProducer).setCallback(callbackCaptor!!.capture())
        val producerLifecycle = callbackCaptor.getValue()

        // Calling onSurfaceAvailable does not do anything, since the surface was never cleaned up.
        producerLifecycle.onSurfaceAvailable()
        Mockito.verifyNoMoreInteractions(mockProducer)

        videoPlayer.dispose()
    }

    @Test
    fun disposeReleasesExoPlayerBeforeTexture() {
        val videoPlayer = createVideoPlayer()

        videoPlayer.dispose()

        // Regression test for https://github.com/flutter/flutter/issues/156158.
        // The player must be destroyed before the surface it is writing to.
        val inOrder = Mockito.inOrder(mockExoPlayer, mockProducer)
        inOrder.verify<ExoPlayer?>(mockExoPlayer).release()
        inOrder.verify<SurfaceProducer?>(mockProducer).release()
    }

    @Test
    fun create_withBackBufferDuration_setsLoadControl() {
        val mockContext = Mockito.mock<Context>(Context::class.java)
        val options = VideoPlayerOptions()
        options.backBufferDurationMs = 20000L

        Mockito.mockConstruction<ExoPlayer.Builder?>(
            ExoPlayer.Builder::class.java,
            MockedConstruction.MockInitializer { mock: ExoPlayer.Builder?, context: MockedConstruction.Context? ->
                Mockito.`when`<ExoPlayer.Builder?>(
                    mock!!.setLoadControl(
                        ArgumentMatchers.any<LoadControl?>()
                    )
                ).thenReturn(mock)
                Mockito.`when`<ExoPlayer.Builder?>(mock.setTrackSelector(ArgumentMatchers.any<TrackSelector?>()))
                    .thenReturn(mock)
                Mockito.`when`<ExoPlayer.Builder?>(mock.setMediaSourceFactory(ArgumentMatchers.any<MediaSource.Factory?>()))
                    .thenReturn(mock)
                Mockito.`when`<ExoPlayer?>(mock.build()).thenReturn(mockExoPlayer)
            }).use { mockedBuilder ->
            val player =
                TextureVideoPlayer.Companion.create(
                    mockContext, mockEvents!!, mockProducer!!, fakeVideoAsset!!, options
                )
            Assert.assertEquals(1, mockedBuilder.constructed().size.toLong())
            val builderMock = mockedBuilder.constructed().get(0)
            Mockito.verify<ExoPlayer.Builder?>(builderMock)
                .setLoadControl(ArgumentMatchers.any<LoadControl?>())
            player.dispose()
        }
    }

    companion object {
        private const val FAKE_ASSET_URL = "https://flutter.dev/movie.mp4"
    }
}
