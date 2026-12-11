// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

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

  /// The space above and below a section header's text.
  static const EdgeInsets headerPadding = EdgeInsets.only(top: 17.0, bottom: 6.0);

  /// The space above and below a section footer's text.
  static const EdgeInsets footerPadding = EdgeInsets.only(top: 6.0, bottom: 12.0);

  /// The space above a section with no header, and below one with no footer.
  static const double sectionSpacing = 17.5;
}
