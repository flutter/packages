// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.googlemaps

import com.google.android.gms.maps.GoogleMapOptions
import org.junit.Test
import org.mockito.kotlin.mock
import org.mockito.kotlin.verify

class GoogleMapBuilderTest {
  @Test
  fun setBackgroundColorConfiguresMapCreationOptions() {
    val options = mock<GoogleMapOptions>()
    val builder = GoogleMapBuilder(options)
    val backgroundColor = 0xFF123456.toInt()

    builder.setBackgroundColor(backgroundColor)

    verify(options).backgroundColor(backgroundColor)
  }
}
