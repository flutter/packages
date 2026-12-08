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
import org.junit.Assert
import org.junit.Test
import org.junit.function.ThrowingRunnable
import org.junit.runner.RunWith
import org.mockito.ArgumentMatchers
import org.mockito.Mockito
import org.robolectric.RobolectricTestRunner
import java.util.Objects

/**
 * Unit tests for [VideoAsset].
 * 
 * 
 * This test suite *narrowly verifies* that the [VideoAsset] factory methods, [ ][fromRemoteUrl] and [ ][fromAssetUrl] follow the contract they have documented.
 * 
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
                HashMap<String?, String?>(),
                userAgent
            )

        val mockFactory: DefaultHttpDataSource.Factory = mockHttpFactory()

        // Cast to HttpVideoAsset to call a testing-only method to intercept calls.
        (asset as HttpVideoAsset)
            .getMediaSourceFactory(
                ApplicationProvider.getApplicationContext<Context?>(),
                mockFactory
            )

        Mockito.verify<DefaultHttpDataSource.Factory?>(mockFactory).setUserAgent(userAgent)
        Mockito.verify<DefaultHttpDataSource.Factory?>(mockFactory)
            .setAllowCrossProtocolRedirects(true)
        Mockito.verify<DefaultHttpDataSource.Factory?>(mockFactory, Mockito.never())
            .setDefaultRequestProperties(
                ArgumentMatchers.anyMap<String?, String?>()
            )
    }

    // This tests that without using the overrides we get a working, non-mocked object.
    //
    // I guess you could also start a local HTTP server, and try fetching with it, YMMV.
    @Test
    fun remoteVideoGetMediaSourceFactoryInProductionReturnsRealMediaSource() {
        val asset =
            VideoAsset.Companion.fromRemoteUrl(
                "https://flutter.dev/video.mp4",
                VideoAsset.StreamingFormat.UNKNOWN,
                HashMap<String?, String?>(),
                null
            )

        val source =
            asset
                .getMediaSourceFactory(ApplicationProvider.getApplicationContext<Context?>())
                .createMediaSource(asset.mediaItem)
        Assert.assertEquals(
            Uri.parse("https://flutter.dev/video.mp4"),
            Objects.requireNonNull<LocalConfiguration?>(source.getMediaItem().localConfiguration).uri
        )
    }

    @Test
    fun remoteVideoSetsAdditionalHttpHeadersIfProvided() {
        val headers: MutableMap<String?, String?> = HashMap<String?, String?>()
        headers.put("X-Cache-Forever", "true")

        val asset =
            VideoAsset.Companion.fromRemoteUrl(
                "https://flutter.dev/video.mp4", VideoAsset.StreamingFormat.UNKNOWN, headers, null
            )

        val mockFactory: DefaultHttpDataSource.Factory = mockHttpFactory()

        // Cast to HttpVideoAsset to call a testing-only method to intercept calls.
        (asset as HttpVideoAsset)
            .getMediaSourceFactory(
                ApplicationProvider.getApplicationContext<Context?>(),
                mockFactory
            )

        Mockito.verify<DefaultHttpDataSource.Factory?>(mockFactory)
            .setAllowCrossProtocolRedirects(true)
        Mockito.verify<DefaultHttpDataSource.Factory?>(mockFactory)
            .setDefaultRequestProperties(headers)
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
            mediaItem.localConfiguration!!.uri, Uri.parse("rtsp://test:pass@flutter.dev/stream")
        )
    }

    companion object {
        private fun mockHttpFactory(): DefaultHttpDataSource.Factory {
            val httpFactory =
                Mockito.mock<DefaultHttpDataSource.Factory>(DefaultHttpDataSource.Factory::class.java)
            Mockito.`when`<DefaultHttpDataSource.Factory?>(httpFactory.setUserAgent(ArgumentMatchers.any<String?>()))
                .thenReturn(httpFactory)
            Mockito.`when`<DefaultHttpDataSource.Factory?>(
                httpFactory.setAllowCrossProtocolRedirects(
                    ArgumentMatchers.anyBoolean()
                )
            ).thenReturn(httpFactory)
            Mockito.`when`<DefaultHttpDataSource.Factory?>(
                httpFactory.setDefaultRequestProperties(
                    ArgumentMatchers.anyMap<String?, String?>()
                )
            ).thenReturn(httpFactory)
            return httpFactory
        }
    }
}
