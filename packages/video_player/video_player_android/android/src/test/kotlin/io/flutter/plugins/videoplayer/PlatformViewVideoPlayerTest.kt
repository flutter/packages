// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import android.content.Context
import androidx.annotation.OptIn
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.LoadControl
import androidx.media3.exoplayer.source.MediaSource
import androidx.media3.exoplayer.trackselection.TrackSelector
import io.flutter.plugins.videoplayer.platformview.PlatformViewVideoPlayer
import org.junit.Assert
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.ArgumentMatchers
import org.mockito.Mock
import org.mockito.MockedConstruction
import org.mockito.Mockito
import org.mockito.junit.MockitoJUnit
import org.mockito.junit.MockitoRule
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class PlatformViewVideoPlayerTest {
    private var fakeVideoAsset: FakeVideoAsset? = null

    @Mock
    private val mockEvents: VideoPlayerCallbacks? = null

    @Mock
    private val mockExoPlayer: ExoPlayer? = null

    @Rule
    var initRule: MockitoRule = MockitoJUnit.rule()

    @Before
    fun setUp() {
        fakeVideoAsset = FakeVideoAsset(FAKE_ASSET_URL)
    }

    @OptIn(markerClass = UnstableApi::class)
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
                PlatformViewVideoPlayer.Companion.create(
                    mockContext, mockEvents!!, fakeVideoAsset!!, options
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
