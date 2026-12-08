// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import android.content.Context
import android.os.Build
import android.view.Surface
import android.view.SurfaceHolder
import android.view.SurfaceView
import android.view.View
import androidx.media3.exoplayer.ExoPlayer
import androidx.test.core.app.ApplicationProvider
import io.flutter.plugins.videoplayer.platformview.PlatformVideoView
import org.junit.Assert
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.ArgumentMatchers
import org.mockito.Mockito
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows
import org.robolectric.annotation.Config
import java.util.Objects

/** Unit tests for [PlatformVideoView].  */
@RunWith(RobolectricTestRunner::class)
class PlatformVideoViewTest {
    @Test
    @Config(sdk = [34])
    @Throws(Exception::class)
    fun surfaceCreatedBindsSurfaceWithoutSeekOutsideAndroid9() {
        val context = ApplicationProvider.getApplicationContext<Context>()
        val exoPlayer = Mockito.mock<ExoPlayer>(ExoPlayer::class.java)

        val view = PlatformVideoView(context, exoPlayer)

        // Get the internal SurfaceView via reflection for testing.
        val field = PlatformVideoView::class.java.getDeclaredField("surfaceView")
        field.setAccessible(true)
        val surfaceView = field.get(view) as SurfaceView?

        // Bypass FakeSurfaceHolder to get the callback registered by PlatformVideoView
        val shadowView = Shadows.shadowOf(surfaceView)
        val callbacks: Iterable<SurfaceHolder.Callback?>? =
            shadowView.getFakeSurfaceHolder().getCallbacks()
        Assert.assertNotNull("SurfaceCallbacks should not be null", callbacks)

        val callback = callbacks!!.iterator().next()
        Assert.assertNotNull("Callback must exist", callback)

        val mockSurface = Mockito.mock<Surface>(Surface::class.java)
        Mockito.`when`<Boolean?>(mockSurface.isValid()).thenReturn(true)
        val mockHolder = Mockito.mock<SurfaceHolder>(SurfaceHolder::class.java)
        Mockito.`when`<Surface?>(mockHolder.getSurface()).thenReturn(mockSurface)

        // Trigger manually
        callback!!.surfaceCreated(mockHolder)

        // Verify it used the manual surface mechanism instead of setVideoSurfaceView()
        Mockito.verify<ExoPlayer?>(exoPlayer).setVideoSurface(mockSurface)
        Mockito.verify<ExoPlayer?>(exoPlayer, Mockito.never()).seekTo(ArgumentMatchers.anyLong())
    }

    @Test
    @Config(sdk = [Build.VERSION_CODES.P])
    @Throws(Exception::class)
    fun surfaceCreatedSeeksOnAndroid9() {
        val context = ApplicationProvider.getApplicationContext<Context>()
        val exoPlayer = Mockito.mock<ExoPlayer>(ExoPlayer::class.java)
        val view = PlatformVideoView(context, exoPlayer)

        val field = PlatformVideoView::class.java.getDeclaredField("surfaceView")
        field.setAccessible(true)
        val surfaceView = field.get(view) as SurfaceView?

        val shadowView = Shadows.shadowOf(surfaceView)
        val callbacks: Iterable<SurfaceHolder.Callback?>? =
            shadowView.getFakeSurfaceHolder().getCallbacks()
        Assert.assertNotNull("SurfaceCallbacks should not be null", callbacks)

        val callback = callbacks!!.iterator().next()
        Assert.assertNotNull("Callback must exist", callback)

        val mockSurface = Mockito.mock<Surface>(Surface::class.java)
        Mockito.`when`<Boolean?>(mockSurface.isValid()).thenReturn(true)
        val mockHolder = Mockito.mock<SurfaceHolder>(SurfaceHolder::class.java)
        Mockito.`when`<Surface?>(mockHolder.getSurface()).thenReturn(mockSurface)
        Mockito.`when`<Boolean?>(exoPlayer.getPlayWhenReady()).thenReturn(false)
        Mockito.`when`<Long?>(exoPlayer.getCurrentPosition()).thenReturn(0L)

        callback!!.surfaceCreated(mockHolder)

        Mockito.verify<ExoPlayer?>(exoPlayer).setVideoSurface(mockSurface)
        Mockito.verify<ExoPlayer?>(exoPlayer).seekTo(1)
    }

    @Test
    @Config(sdk = [34])
    @Throws(Exception::class)
    fun rebindsSurfaceWhenVisibilityChangesToVisible() {
        val context = ApplicationProvider.getApplicationContext<Context>()
        val exoPlayer = Mockito.mock<ExoPlayer>(ExoPlayer::class.java)
        val view = PlatformVideoView(context, exoPlayer)

        val field = PlatformVideoView::class.java.getDeclaredField("surfaceView")
        field.setAccessible(true)
        val surfaceView =
            Mockito.spy<SurfaceView>(Objects.requireNonNull<Any?>(field.get(view)) as SurfaceView)
        Mockito.`when`<Boolean?>(surfaceView.isShown()).thenReturn(true)
        field.set(view, surfaceView) // Inject the spy back

        val mockSurface = Mockito.mock<Surface>(Surface::class.java)
        Mockito.`when`<Boolean?>(mockSurface.isValid()).thenReturn(true)
        val mockHolder = Mockito.mock<SurfaceHolder>(SurfaceHolder::class.java)
        Mockito.`when`<Surface?>(mockHolder.getSurface()).thenReturn(mockSurface)
        Mockito.`when`<SurfaceHolder?>(surfaceView.getHolder()).thenReturn(mockHolder)

        // Trigger visibility changed
        val method = View::class.java.getDeclaredMethod(
            "onVisibilityChanged",
            View::class.java,
            Int::class.javaPrimitiveType
        )
        method.setAccessible(true)
        method.invoke(surfaceView, surfaceView, View.VISIBLE)

        Mockito.verify<ExoPlayer?>(exoPlayer).setVideoSurface(mockSurface)
        Mockito.verify<ExoPlayer?>(exoPlayer, Mockito.never()).seekTo(ArgumentMatchers.anyLong())
    }
}
