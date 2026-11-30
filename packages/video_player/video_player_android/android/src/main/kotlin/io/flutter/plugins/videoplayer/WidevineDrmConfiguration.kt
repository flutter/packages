// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

package io.flutter.plugins.videoplayer

/**
 * The Widevine DRM information needed to play a protected [HttpVideoAsset].
 *
 * This is the plugin-level equivalent of the Pigeon [PlatformWidevineDrmConfiguration] message, so
 * that [VideoAsset] doesn't depend on generated types.
 */
internal class WidevineDrmConfiguration(
    /** The license acquisition URL of the Widevine license server. */
    val licenseUri: String,
    licenseHeaders: Map<String, String>
) {
  /** Headers to attach to each license request sent to [licenseUri]. */
  val licenseHeaders: Map<String, String> = licenseHeaders.toMap()
}
