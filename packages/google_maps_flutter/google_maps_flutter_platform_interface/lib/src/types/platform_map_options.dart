// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart' show immutable;

/// Base class for platform-specific map options.
///
/// Platform implementations can add platform-specific options
/// by extending this class.
@immutable
base class PlatformMapOptions {
  /// Creates platform-specific map options.
  const PlatformMapOptions();
}
