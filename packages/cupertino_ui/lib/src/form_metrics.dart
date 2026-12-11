// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';

/// Spacing in iOS forms, measured from SwiftUI's `Form` on iOS 18.5.
@internal
abstract final class FormMetrics {
  /// The space between a form row's edges and its content.
  static const double rowInset = 20.0;

  /// The space between a form row's prefix and its child.
  static const double prefixGap = 8.0;

  /// A form row's minimum height.
  static const double rowMinHeight = 44.0;

  /// The space above and below a form row's text.
  static const double rowTextPadding = 11.0;
}
