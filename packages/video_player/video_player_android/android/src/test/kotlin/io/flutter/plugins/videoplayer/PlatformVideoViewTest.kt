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
import java.util.Objects
import org.junit.Assert
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.kotlin.any
import org.mockito.kotlin.mock
import org.mockito.kotlin.never
import org.mockito.kotlin.spy
import org.mockito.kotlin.verify
import org.mockito.kotlin.whenever
import org.robolectric.RobolectricTestRunner
import org.robolectric.Shadows
import org.robolectric.annotation.Config

/** Unit tests for [PlatformVideoView]. */
@RunWith(RobolectricTestRunner::class)
class PlatformVideoViewTest {
  @Test
  @Config(sdk = [34])
  fun surfaceCreatedBindsSurfaceWithoutSeekOutsideAndroid9() {
    val context = ApplicationProvider.getApplicationContext<Context>()
    val exoPlayer = mock<ExoPlayer>()

    val view = PlatformVideoView(context, exoPlayer)

    // Get the internal SurfaceView via reflection for testing.
    val field = PlatformVideoView::class.java.getDeclaredField("surfaceView")
    field.isAccessible = true
    val surfaceView = field.get(view) as SurfaceView?

    // Bypass FakeSurfaceHolder to get the callback registered by PlatformVideoView
    val shadowView = Shadows.shadowOf(surfaceView)
    val callbacks: Iterable<SurfaceHolder.Callback?>? = shadowView.fakeSurfaceHolder.callbacks
    Assert.assertNotNull("SurfaceCallbacks should not be null", callbacks)

    val callback = callbacks!!.iterator().next()
    Assert.assertNotNull("Callback must exist", callback)

    val mockSurface = mock<Surface>()
    whenever(mockSurface.isValid).thenReturn(true)
    val mockHolder = mock<SurfaceHolder>()
    whenever(mockHolder.surface).thenReturn(mockSurface)

    // Trigger manually
    callback!!.surfaceCreated(mockHolder)

    // Verify it used the manual surface mechanism instead of setVideoSurfaceView()
    verify(exoPlayer).setVideoSurface(mockSurface)
    verify(exoPlayer, never()).seekTo(any())
  }

  @Test
  @Config(sdk = [Build.VERSION_CODES.P])
  fun surfaceCreatedSeeksOnAndroid9() {
    val context = ApplicationProvider.getApplicationContext<Context>()
    val exoPlayer = mock<ExoPlayer>()
    val view = PlatformVideoView(context, exoPlayer)

    val field = PlatformVideoView::class.java.getDeclaredField("surfaceView")
    field.isAccessible = true
    val surfaceView = field.get(view) as SurfaceView?

    val shadowView = Shadows.shadowOf(surfaceView)
    val callbacks: Iterable<SurfaceHolder.Callback?>? = shadowView.fakeSurfaceHolder.callbacks
    Assert.assertNotNull("SurfaceCallbacks should not be null", callbacks)

    val callback = callbacks!!.iterator().next()
    Assert.assertNotNull("Callback must exist", callback)

    val mockSurface = mock<Surface>()
    whenever(mockSurface.isValid).thenReturn(true)
    val mockHolder = mock<SurfaceHolder>()
    whenever(mockHolder.surface).thenReturn(mockSurface)
    whenever(exoPlayer.playWhenReady).thenReturn(false)
    whenever(exoPlayer.currentPosition).thenReturn(0L)

    callback!!.surfaceCreated(mockHolder)

    verify(exoPlayer).setVideoSurface(mockSurface)
    verify(exoPlayer).seekTo(1)
  }

  @Test
  @Config(sdk = [34])
  fun rebindsSurfaceWhenVisibilityChangesToVisible() {
    val context = ApplicationProvider.getApplicationContext<Context>()
    val exoPlayer = mock<ExoPlayer>()
    val view = PlatformVideoView(context, exoPlayer)

    val field = PlatformVideoView::class.java.getDeclaredField("surfaceView")
    field.isAccessible = true
    val surfaceView = spy(Objects.requireNonNull(field.get(view)) as SurfaceView)
    whenever(surfaceView.isShown).thenReturn(true)
    field.set(view, surfaceView) // Inject the spy back

    val mockSurface = mock<Surface>()
    whenever(mockSurface.isValid).thenReturn(true)
    val mockHolder = mock<SurfaceHolder>()
    whenever(mockHolder.surface).thenReturn(mockSurface)
    whenever(surfaceView.holder).thenReturn(mockHolder)

    // Trigger visibility changed
    val method =
        View::class
            .java
            .getDeclaredMethod(
                "onVisibilityChanged", View::class.java, Int::class.javaPrimitiveType)
    method.isAccessible = true
    method.invoke(surfaceView, surfaceView, View.VISIBLE)

    verify(exoPlayer).setVideoSurface(mockSurface)
    verify(exoPlayer, never()).seekTo(any())
  }
}
