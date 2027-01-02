// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import android.content.Context
import androidx.media3.exoplayer.ExoPlayer
import androidx.test.core.app.ApplicationProvider
import io.flutter.plugins.videoplayer.platformview.PlatformVideoView
import io.flutter.plugins.videoplayer.platformview.PlatformVideoViewFactory
import io.flutter.plugins.videoplayer.platformview.PlatformVideoViewFactory.VideoPlayerProvider
import org.junit.Assert.assertTrue
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.kotlin.mock
import org.mockito.kotlin.verify
import org.mockito.kotlin.whenever
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class PlatformVideoViewFactoryTest {
  @Test
  fun createsPlatformVideoViewBasedOnSuppliedArguments() {
    val videoPlayerProvider = mock<VideoPlayerProvider>()
    val videoPlayer = mock<VideoPlayer>()
    val context = ApplicationProvider.getApplicationContext<Context>()
    val exoPlayer = ExoPlayer.Builder(context).build()
    val playerId = 1L

    whenever(videoPlayerProvider.getVideoPlayer(playerId)).thenReturn(videoPlayer)
    whenever(videoPlayer.exoPlayer).thenReturn(exoPlayer)

    val factory = PlatformVideoViewFactory(videoPlayerProvider)
    val args = PlatformVideoViewCreationParams(playerId)

    val view = factory.create(context, 0, args)

    assertTrue(view is PlatformVideoView)
    verify(videoPlayerProvider).getVideoPlayer(playerId)
    verify(videoPlayer).exoPlayer

    exoPlayer.release()
  }
}
