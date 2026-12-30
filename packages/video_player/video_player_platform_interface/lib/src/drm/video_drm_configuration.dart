// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';

// Imported for the [DataSource] doc reference.
import '../../video_player_platform_interface.dart';

/// Base class for DRM configuration passed to [DataSource.drmConfiguration].
///
/// Each subclass describes one DRM system. Systems that can be supported by
/// more than one platform implementation, such as [WidevineDrmConfiguration],
/// are defined in this package. Systems that are specific to a single platform
/// implementation are defined in that implementation's package, such as
/// `FairPlayDrmConfiguration` from `video_player_avfoundation`.
///
/// Platform implementations should recognize only the subclasses for the DRM
/// systems they support, and should throw an [UnsupportedError] for any other
/// subclass.
///
/// This class is `base` so that it can't be implemented, which allows members
/// to be added to it without a breaking change.
@immutable
abstract base class VideoDrmConfiguration {
  /// Allows subclasses to be const constructed.
  const VideoDrmConfiguration();
}
