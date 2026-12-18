// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.
package io.flutter.plugins.videoplayer

import android.content.Context
import androidx.media3.common.MediaItem
import androidx.media3.exoplayer.source.MediaSource
import androidx.media3.test.utils.FakeMediaSourceFactory

/** A fake implementation of the [VideoAsset] class. */
internal class FakeVideoAsset(
    assetUrl: String?,
    private val mediaSourceFactory: MediaSource.Factory = FakeMediaSourceFactory()
) : VideoAsset(assetUrl) {
  override val mediaItem: MediaItem
    get() = MediaItem.Builder().setUri(assetUrl).build()

  override fun getMediaSourceFactory(context: Context): MediaSource.Factory {
    return mediaSourceFactory
  }
}
