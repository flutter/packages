// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import android.content.Context
import androidx.annotation.OptIn
import androidx.media3.common.util.UnstableApi
import androidx.media3.exoplayer.ExoPlayer
import io.flutter.plugins.videoplayer.platformview.PlatformViewVideoPlayer
import org.junit.Assert
import org.junit.Before
import org.junit.Rule
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.junit.MockitoJUnit
import org.mockito.junit.MockitoRule
import org.mockito.kotlin.any
import org.mockito.kotlin.mock
import org.mockito.kotlin.mockConstruction
import org.mockito.kotlin.verify
import org.mockito.kotlin.whenever
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class PlatformViewVideoPlayerTest {
  private var fakeVideoAsset: FakeVideoAsset? = null

  private val mockEvents: VideoPlayerCallbacks = mock()

  private val mockExoPlayer: ExoPlayer = mock()

  @Rule var initRule: MockitoRule = MockitoJUnit.rule()

  @Before
  fun setUp() {
    fakeVideoAsset = FakeVideoAsset(FAKE_ASSET_URL)
  }

  @OptIn(UnstableApi::class)
  @Test
  fun create_withBackBufferDuration_setsLoadControl() {
    val mockContext = mock<Context>()
    val options = VideoPlayerOptions()
    options.backBufferDurationMs = 20000L

    mockConstruction<ExoPlayer.Builder> { mock, _ ->
          whenever(mock.setLoadControl(any())).thenReturn(mock)
          whenever(mock.setTrackSelector(any())).thenReturn(mock)
          whenever(mock.setMediaSourceFactory(any())).thenReturn(mock)
          whenever(mock.build()).thenReturn(mockExoPlayer)
        }
        .use { mockedBuilder ->
          val player =
              PlatformViewVideoPlayer.Companion.create(
                  mockContext, mockEvents, fakeVideoAsset!!, options)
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
