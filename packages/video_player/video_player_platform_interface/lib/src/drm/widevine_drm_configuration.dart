// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';

import 'video_drm_configuration.dart';

/// Configuration for playing Widevine-protected content.
///
/// Widevine is not tied to a single platform, so this configuration is shared
/// by every platform implementation that supports it. Implementations that do
/// not support Widevine should reject it like any other unsupported
/// [VideoDrmConfiguration].
///
/// The license exchange itself is performed by the platform implementation,
/// using [licenseUri] and [licenseHeaders].
@immutable
base class WidevineDrmConfiguration extends VideoDrmConfiguration {
  /// Creates a configuration for Widevine playback.
  const WidevineDrmConfiguration({
    required this.licenseUri,
    this.licenseHeaders = const <String, String>{},
  });

  /// The license acquisition URL of the Widevine license server.
  final Uri licenseUri;

  /// Headers to attach to each license request sent to [licenseUri].
  ///
  /// This is typically where provider-specific authorization tokens go.
  final Map<String, String> licenseHeaders;
}
