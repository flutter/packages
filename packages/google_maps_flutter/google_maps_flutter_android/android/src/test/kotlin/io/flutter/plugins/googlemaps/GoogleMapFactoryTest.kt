// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.googlemaps

import android.content.Context
import androidx.test.core.app.ApplicationProvider
import io.flutter.plugin.common.BinaryMessenger
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.Mockito.mockConstruction
import org.mockito.kotlin.any
import org.mockito.kotlin.mock
import org.mockito.kotlin.never
import org.mockito.kotlin.verify
import org.mockito.kotlin.whenever
import org.robolectric.RobolectricTestRunner

@RunWith(RobolectricTestRunner::class)
class GoogleMapFactoryTest {
  @Test
  fun createDoesNotSetBackgroundColorWhenNull() {
    val builder = createMap(backgroundColor = null)

    verify(builder, never()).setBackgroundColor(any())
  }

  @Test
  fun createForwardsConfiguredBackgroundColor() {
    val argb = 0xFF123456L
    val builder = createMap(backgroundColor = PlatformColor(argb))

    verify(builder).setBackgroundColor(argb.toInt())
  }

  private fun createMap(backgroundColor: PlatformColor?): GoogleMapBuilder {
    val context = ApplicationProvider.getApplicationContext<Context>()
    val binaryMessenger = mock<BinaryMessenger>()
    val lifecycleProvider = mock<LifecycleProvider>()
    val mapConfiguration = mock<PlatformMapConfiguration>()
    val creationParams = mock<PlatformMapViewCreationParams>()
    whenever(mapConfiguration.backgroundColor).thenReturn(backgroundColor)
    whenever(creationParams.mapConfiguration).thenReturn(mapConfiguration)
    whenever(creationParams.initialCameraPosition)
        .thenReturn(PlatformCameraPosition(0.0, PlatformLatLng(0.0, 0.0), 0.0, 0.0))

    return mockConstruction(GoogleMapBuilder::class.java).use { builders ->
      val factory = GoogleMapFactory(binaryMessenger, context, lifecycleProvider)
      factory.create(context, 0, creationParams)
      builders.constructed().single()
    }
  }
}
