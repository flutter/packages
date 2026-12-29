// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// Spacing in iOS forms, measured from SwiftUI's `Form` on iOS 18.5.
@internal
abstract final class FormMetrics {
  // iOS 18.5: the smallest phones with the wide margin, and the smallest tablet side.
  static const double _wideMarginMinShortestSide = 393.0;
  static const double _tabletMinShortestSide = 600.0;

  /// iOS's layout margin on phones whose shortest side is at least [_wideMarginMinShortestSide].
  static const double wideLayoutMargin = 20.0;

  /// iOS's layout margin on narrower phones and on iPad.
  static const double narrowLayoutMargin = 16.0;

  /// iOS's layout margin for this screen: the space between a form row's edges and its content,
  /// and between an inset-grouped section's card and the screen's sides.
  static double layoutMargin(BuildContext context) {
    final double shortestSide = MediaQuery.sizeOf(context).shortestSide;
    return shortestSide >= _wideMarginMinShortestSide && shortestSide < _tabletMinShortestSide
        ? wideLayoutMargin
        : narrowLayoutMargin;
  }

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
