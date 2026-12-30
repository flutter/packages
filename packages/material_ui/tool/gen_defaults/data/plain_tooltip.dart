// Copyright 2013 The Flutter Authors
// Use of this source code is governed by a BSD-style license that can be
// found in the LICENSE file.

// Version: 42.2.5

// dart format off
import 'color_role.dart';
import 'shape_struct.dart';
import 'typescale.dart';
import 'typescale_struct.dart';

class TokenPlainTooltip {
  /// md.comp.plain-tooltip.container.color
  static const TokenColorRole containerColor = TokenColorRole.inverseSurface;

  /// md.comp.plain-tooltip.container.shape
  static const ShapeStruct containerShape = ShapeStruct(
    family: 'SHAPE_FAMILY_ROUNDED_CORNERS',
    topLeft: 4.00,
    topRight: 4.00,
    bottomLeft: 4.00,
    bottomRight: 4.00,
  );

  /// md.comp.plain-tooltip.gap.trigger-tooltip
  static const double gapTriggerTooltip = 4.00;

  /// md.comp.plain-tooltip.max-height
  static const double maxHeight = 56.00;

  /// md.comp.plain-tooltip.max-width
  static const double maxWidth = 320.00;

  /// md.comp.plain-tooltip.min-height
  static const double minHeight = 24.00;

  /// md.comp.plain-tooltip.min-width
  static const double minWidth = 40.00;

  /// md.comp.plain-tooltip.padding.horizontal
  static const double paddingHorizontal = 8.00;

  /// md.comp.plain-tooltip.padding.vertical
  static const double paddingVertical = 4.00;

  /// md.comp.plain-tooltip.supporting-text.color
  static const TokenColorRole supportingTextColor =
      TokenColorRole.inverseOnSurface;

  /// md.comp.plain-tooltip.supporting-text.type
  static const TypescaleStruct supportingTextType = TokenTypescale.bodySmall;
}
