// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import android.content.Context
import android.net.Uri
import androidx.media3.common.MediaItem.LocalConfiguration
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.test.core.app.ApplicationProvider
import io.flutter.plugins.videoplayer.VideoAsset.Companion.fromAssetUrl
import io.flutter.plugins.videoplayer.VideoAsset.Companion.fromRemoteUrl
import io.flutter.plugins.videoplayer.VideoAsset.Companion.fromRtspUrl
import java.util.Objects
import org.junit.Assert
import org.junit.Test
import org.junit.function.ThrowingRunnable
import org.junit.runner.RunWith
import org.mockito.kotlin.any
import org.mockito.kotlin.mock
import org.mockito.kotlin.never
import org.mockito.kotlin.verify
import org.mockito.kotlin.whenever
import org.robolectric.RobolectricTestRunner

/**
 * Unit tests for [VideoAsset].
 *
 * This test suite *narrowly verifies* that the [VideoAsset] factory methods, [ ][fromRemoteUrl] and
 * [ ][fromAssetUrl] follow the contract they have documented.
 *
 * In other tests of the player, a fake asset is likely to be used.
 */
@RunWith(RobolectricTestRunner::class)
class VideoAssetTest {
  @Test
  fun localVideoRequiresAssetUrl() {
    Assert.assertThrows<IllegalArgumentException?>(
        IllegalArgumentException::class.java,
        ThrowingRunnable { fromAssetUrl("https://not.local/video.mp4") })
  }

  @Test
  fun localVideoCreatesMediaItem() {
    val asset = fromAssetUrl("asset:///asset-key")
    val mediaItem = asset.mediaItem

    checkNotNull(mediaItem.localConfiguration)
    Assert.assertEquals(mediaItem.localConfiguration!!.uri, Uri.parse("asset:///asset-key"))
  }

  @Test
  fun remoteVideoSetsUserAgentAndCrossProtocolRedirects() {
    val userAgent = "A User Agent"
    val asset =
        VideoAsset.Companion.fromRemoteUrl(
            "https://flutter.dev/video.mp4",
            VideoAsset.StreamingFormat.UNKNOWN,
            emptyMap(),
            userAgent)

    val mockFactory: DefaultHttpDataSource.Factory = mockHttpFactory()

    // Cast to HttpVideoAsset to call a testing-only method to intercept calls.
    (asset as HttpVideoAsset).getMediaSourceFactory(
        ApplicationProvider.getApplicationContext<Context?>(), mockFactory)

    verify(mockFactory).setUserAgent(userAgent)
    verify(mockFactory).setAllowCrossProtocolRedirects(true)
    verify(mockFactory, never()).setDefaultRequestProperties(any())
  }

  // This tests that without using the overrides we get a working, non-mocked object.
  //
  // I guess you could also start a local HTTP server, and try fetching with it, YMMV.
  @Test
  fun remoteVideoGetMediaSourceFactoryInProductionReturnsRealMediaSource() {
    val asset =
        VideoAsset.Companion.fromRemoteUrl(
            "https://flutter.dev/video.mp4", VideoAsset.StreamingFormat.UNKNOWN, emptyMap(), null)

    val source =
        asset
            .getMediaSourceFactory(ApplicationProvider.getApplicationContext<Context?>())
            .createMediaSource(asset.mediaItem)
    Assert.assertEquals(
        Uri.parse("https://flutter.dev/video.mp4"),
        Objects.requireNonNull<LocalConfiguration?>(source.getMediaItem().localConfiguration).uri)
  }

  @Test
  fun remoteVideoSetsAdditionalHttpHeadersIfProvided() {
    val headers = HashMap<String, String>()
    headers.put("X-Cache-Forever", "true")

    val asset =
        VideoAsset.Companion.fromRemoteUrl(
            "https://flutter.dev/video.mp4", VideoAsset.StreamingFormat.UNKNOWN, headers, null)

    val mockFactory: DefaultHttpDataSource.Factory = mockHttpFactory()

    // Cast to HttpVideoAsset to call a testing-only method to intercept calls.
    (asset as HttpVideoAsset).getMediaSourceFactory(
        ApplicationProvider.getApplicationContext<Context?>(), mockFactory)

    verify(mockFactory).setAllowCrossProtocolRedirects(true)
    verify(mockFactory).setDefaultRequestProperties(headers)
  }

  @Test
  fun rtspVideoRequiresRtspUrl() {
    Assert.assertThrows<IllegalArgumentException?>(
        IllegalArgumentException::class.java,
        ThrowingRunnable { fromRtspUrl("https://not.rtsp/video.mp4") })
  }

  @Test
  fun rtspVideoCreatesMediaItem() {
    val asset = fromRtspUrl("rtsp://test:pass@flutter.dev/stream")
    val mediaItem = asset.mediaItem

    checkNotNull(mediaItem.localConfiguration)
    Assert.assertEquals(
        mediaItem.localConfiguration!!.uri, Uri.parse("rtsp://test:pass@flutter.dev/stream"))
  }

  companion object {
    private fun mockHttpFactory(): DefaultHttpDataSource.Factory {
      val httpFactory = mock<DefaultHttpDataSource.Factory>()
      whenever(httpFactory.setUserAgent(any())).thenReturn(httpFactory)
      whenever(httpFactory.setAllowCrossProtocolRedirects(any())).thenReturn(httpFactory)
      whenever(httpFactory.setDefaultRequestProperties(any())).thenReturn(httpFactory)
      return httpFactory
    }
  }
}
